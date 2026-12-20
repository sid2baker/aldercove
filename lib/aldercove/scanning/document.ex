defmodule Aldercove.Scanning.Document do
  use Ash.Resource,
    domain: Aldercove.Scanning,
    notifiers: [Aldercove.Scanning.Notifier],
    extensions: [MishkaGervaz.Resource],
    data_layer: AshSqlite.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Aldercove.Secrets

  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Web.TableCells

  mishka_gervaz do
    table do
      identity do
        name :scans
        route("/workspace/settings/data")
      end

      source do
        actions do
          read :browse
          get :read
        end

        preload do
          always [:file_size]
        end
      end

      columns do
        default_sort received_at: :desc, id: :desc

        column :filename do
          label(fn -> gettext("Filename") end)
          render(&TableCells.scan_name/1)
        end

        column :received_at do
          label(fn -> gettext("Received (UTC)") end)
          sortable(true)
        end

        column :file_size do
          label(fn -> gettext("Size") end)
          render(&TableCells.file_size/1)
        end
      end

      row do
        selectable true
      end

      row_actions do
        action :delete_scan do
          type :event
          event "delete_scan"

          ui do
            label(fn -> gettext("Delete") end)
          end
        end
      end

      bulk_actions do
        enabled true

        action :delete_scans do
          handler :parent

          ui do
            label(fn -> gettext("Delete selected") end)
          end
        end
      end
    end
  end

  sqlite do
    table "scan_documents"
    repo Aldercove.Repo
  end

  attributes do
    uuid_primary_key :id
    attribute :filename, :binary, allow_nil?: false, sensitive?: true
    attribute :original, :binary, allow_nil?: false, sensitive?: true, select_by_default?: false
    attribute :transcript, :binary, sensitive?: true, select_by_default?: false
    attribute :version, :integer, allow_nil?: false, default: 1
    create_timestamp :received_at
    update_timestamp :updated_at
  end

  calculations do
    # The sealed original includes a 12-byte IV and a 16-byte authentication tag.
    calculate :file_size, :integer, expr(fragment("length(?) - 28", original))
  end

  actions do
    defaults [:read]

    read :browse do
      pagination offset?: true, countable: true, required?: true, default_limit: 20
    end

    destroy :delete do
      require_atomic? false
      change optimistic_lock(:version)
      emit Aldercove.Scanning.Signals, :scan_deleted, fields: [document_id: :id]
    end

    action :recognize, {:array, :map} do
      argument :id, :uuid, allow_nil?: false
      argument :page, :integer, allow_nil?: false
      argument :rect, :map, allow_nil?: false

      run fn input, context ->
        %{id: id, page: page, rect: rect} = input.arguments

        case Aldercove.Scanning.Page.recognize(id, page, rect, context.actor) do
          {:ok, items} ->
            {:ok, items}

          {:error, :timeout} ->
            {:error, Ash.Error.Invalid.Timeout.exception(name: "PDF rendering", timeout: 40_000)}

          _ ->
            {:error, "unreadable selection"}
        end
      end
    end

    read :inbox do
      prepare build(sort: [received_at: :desc, id: :desc])
      pagination offset?: true, default_limit: 20, required?: true
    end

    create :receive do
      accept []
      argument :name, :string, allow_nil?: false, sensitive?: true, constraints: [max_length: 255]
      argument :bytes, :binary, allow_nil?: false, sensitive?: true

      change fn changeset, _ ->
        bytes = Ash.Changeset.get_argument(changeset, :bytes)
        name = Ash.Changeset.get_argument(changeset, :name)

        if is_binary(name) and String.valid?(name) and
             not String.match?(name, ~r/[\/\\\x00-\x1f\x7f]/) and is_binary(bytes) and
             byte_size(bytes) in 1..20_971_520 do
          changeset
          |> Ash.Changeset.force_change_attribute(:filename, Secrets.seal(name, "scan-name"))
          |> Ash.Changeset.force_change_attribute(:original, Secrets.seal(bytes, "scan-original"))
        else
          Ash.Changeset.add_error(changeset, field: :bytes, message: "invalid upload")
        end
      end

      emit Aldercove.Scanning.Signals, :document_received, fields: [document_id: :id]
    end

    update :save_review do
      require_atomic? false
      accept []

      argument :lines, {:array, :string},
        allow_nil?: false,
        sensitive?: true,
        constraints: [max_length: 500, items: [max_length: 2000]]

      argument :sources, {:array, :map},
        default: [],
        allow_nil?: false,
        constraints: [max_length: 500]

      change optimistic_lock(:version)

      change fn changeset, _ ->
        lines = Ash.Changeset.get_argument(changeset, :lines) || []
        sources = Ash.Changeset.get_argument(changeset, :sources) || []
        sources = if sources == [], do: List.duplicate(%{}, length(lines)), else: sources

        if length(lines) == length(sources) and Enum.all?(sources, &valid_source?/1) do
          items =
            Enum.zip_with(lines, sources, fn text, source ->
              %{"text" => text, "source" => source}
            end)

          Ash.Changeset.force_change_attribute(
            changeset,
            :transcript,
            Secrets.seal(Jason.encode!(items), "scan-lines")
          )
        else
          Ash.Changeset.add_error(changeset, field: :sources, message: "invalid location")
        end
      end

      emit Aldercove.Scanning.Signals, :review_saved, fields: [document_id: :id]
    end
  end

  policies do
    policy action([:delete, :browse]) do
      authorize_if {Aldercove.Allowed, permission: "scans.delete"}
    end

    policy action(:recognize) do
      authorize_if {Aldercove.Allowed, permission: "scans.view"}
    end

    policy action(:receive) do
      authorize_if Aldercove.Scanning.Scanner
      authorize_if {Aldercove.Allowed, permission: "scans.view"}
    end

    policy action_type([:read, :update, :destroy]) do
      authorize_if {Aldercove.Allowed, permission: "scans.view"}
    end
  end

  def name(doc), do: Secrets.open(doc.filename, "scan-name")
  def lines(doc), do: Enum.map(items(doc), & &1["text"])
  def items(%{transcript: nil}), do: []

  def items(%{transcript: value}) do
    value
    |> Secrets.open("scan-lines")
    |> Jason.decode!()
    |> Enum.map(fn
      text when is_binary(text) -> manual(text)
      item -> item
    end)
  end

  def manual(text), do: %{"text" => text, "source" => %{}}

  def valid_source?(source) when map_size(source) == 0, do: true

  def valid_source?(%{"view" => view, "box" => _} = source),
    do: Aldercove.Scanning.Adjustment.valid?(view) and valid_source?(Map.delete(source, "view"))

  def valid_source?(%{"automatic" => true, "box" => _} = source),
    do: valid_source?(Map.delete(source, "automatic"))

  def valid_source?(%{"page" => page, "box" => [x, y, w, h]} = source)
      when map_size(source) == 2 and is_integer(page) and page in 1..10000 and
             is_number(x) and is_number(y) and is_number(w) and is_number(h),
      do: x >= 0 and y >= 0 and w > 0 and h > 0 and x + w <= 1.000001 and y + h <= 1.000001

  def valid_source?(_), do: false
end
