defmodule Aldercove.Medication.Plan do
  use Ash.Resource,
    domain: Aldercove.Medication,
    extensions: [MishkaGervaz.Resource],
    data_layer: AshSqlite.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Aldercove.Scanning.{Document, Page}
  alias Aldercove.Secrets
  alias Aldercove.Medication.Draft
  alias Ash.Changeset, as: C

  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Web.TableCells

  mishka_gervaz do
    table do
      identity do
        name :cases
        route("/workspace/settings/data")
      end

      source do
        actions do
          read :browse
          get :read
        end
      end

      columns do
        default_sort updated_at: :desc, id: :desc

        column :id do
          label(fn -> gettext("Case ID") end)
          render(fn id -> String.slice(id, 0, 8) end)
        end

        column :updated_at do
          label(fn -> gettext("Last updated (UTC)") end)
          sortable(true)
        end

        column :review do
          label(fn -> gettext("Status") end)
          format(fn _, plan, _ -> plan end)
          render(&TableCells.case_status/1)
        end
      end

      row do
        selectable true
      end

      row_actions do
        action :delete_case do
          type :event
          event "delete_case"

          ui do
            label(fn -> gettext("Delete") end)
          end
        end
      end

      bulk_actions do
        enabled true

        action :delete_cases do
          handler :parent

          ui do
            label(fn -> gettext("Delete selected") end)
          end
        end
      end
    end
  end

  sqlite do
    table "medication_plans"
    repo Aldercove.Repo
  end

  attributes do
    uuid_primary_key :id
    attribute :images, :binary, sensitive?: true, allow_nil?: false, select_by_default?: false
    attribute :review, :binary, sensitive?: true, allow_nil?: false
    attribute :extraction, :binary, sensitive?: true
    attribute :patient, :binary, sensitive?: true
    attribute :version, :integer, default: 1, allow_nil?: false
    update_timestamp :updated_at
  end

  actions do
    defaults [:read]

    update :begin_extraction do
      require_atomic? false
      accept []

      argument :pages, {:array, :map},
        allow_nil?: false,
        sensitive?: true,
        constraints: [min_length: 1, max_length: 10_000, nil_items?: false]

      argument :language, :string, allow_nil?: false
      change optimistic_lock(:version)

      change fn cs, _ ->
               %{pages: pages, language: language} = cs.arguments

               if is_nil(cs.data.extraction) and items(cs.data) == [] and
                    Aldercove.Medication.Extraction.valid?(pages, language) do
                 job = %{"pages" => pages, "language" => language, "next" => 1}
                 C.force_change_attribute(cs, :extraction, seal(job, "extraction"))
               else
                 C.add_error(cs, field: :pages, message: "invalid extraction")
               end
             end,
             only_when_valid?: true

      emit Aldercove.Medication.Signals, :plan_changed, fields: [plan_id: :id]
    end

    action :extract_page, :string do
      argument :id, :uuid, allow_nil?: false
      argument :version, :integer, allow_nil?: false

      run fn input, context ->
        Aldercove.Medication.Extraction.advance(
          input.arguments.id,
          input.arguments.version,
          context.actor
        )
      end
    end

    update :control_extraction do
      require_atomic? false
      accept []
      argument :command, :atom, allow_nil?: false, constraints: [one_of: [:pause, :stop, :resume]]
      change optimistic_lock(:version)

      change fn cs, _ ->
               case {extraction(cs.data), cs.arguments.command} do
                 {%{} = job, :resume} ->
                   set_job(cs, Map.delete(job, "status"))

                 {%{} = job, command} ->
                   set_job(
                     cs,
                     Map.put(job, "status", if(command == :pause, do: "paused", else: "stopped"))
                   )

                 _ ->
                   C.add_error(cs, field: :command, message: "no active extraction")
               end
             end,
             only_when_valid?: true

      change fn cs, _ ->
        C.after_transaction(cs, fn
          _, {:ok, plan} = result ->
            if cs.arguments.command == :stop,
              do: Aldercove.Medication.Progress.interrupt(plan.id, plan.version)

            Aldercove.Medication.ExtractionAgent.notify(plan.id, :changed)
            result

          _, error ->
            error
        end)
      end

      emit Aldercove.Medication.Signals, :plan_changed, fields: [plan_id: :id]
    end

    update :finish_page do
      require_atomic? false
      accept []

      argument :rows, {:array, :map},
        allow_nil?: false,
        sensitive?: true,
        constraints: [min_length: 1, max_length: 500, nil_items?: false]

      change optimistic_lock(:version)
      change fn cs, _ -> checkpoint(cs) end, only_when_valid?: true
      emit Aldercove.Medication.Signals, :plan_changed, fields: [plan_id: :id]
    end

    update :checkpoint do
      require_atomic? false
      accept []

      argument :layout, :map, sensitive?: true

      argument :rows, {:array, :map},
        allow_nil?: false,
        sensitive?: true,
        constraints: [min_length: 1, max_length: 500, nil_items?: false]

      change optimistic_lock(:version)
      change fn cs, _ -> checkpoint(cs) end, only_when_valid?: true
      emit Aldercove.Medication.Signals, :plan_changed, fields: [plan_id: :id]
    end

    update :cancel_extraction do
      require_atomic? false
      accept []
      change optimistic_lock(:version)
      change set_attribute(:extraction, nil)
      emit Aldercove.Medication.Signals, :plan_changed, fields: [plan_id: :id]
    end

    action :learn_name do
      argument :name, :string,
        allow_nil?: false,
        sensitive?: true,
        constraints: [min_length: 3, max_length: 80, match: ~r/\A\p{L}+(?:-\p{L}+)*\z/u]

      run fn input, _ ->
        case Aldercove.Medication.Dictionary.remember(input.arguments.name) do
          :ok -> :ok
          _ -> {:error, "could not save dictionary"}
        end
      end
    end

    read :browse do
      prepare build(select: [:id, :updated_at, :review, :patient])
      pagination offset?: true, countable: true, required?: true, default_limit: 20
    end

    destroy :delete do
      require_atomic? false
      change optimistic_lock(:version)
      emit Aldercove.Medication.Signals, :case_deleted, fields: [plan_id: :id]
    end

    read :recent do
      prepare build(sort: [updated_at: :desc], select: [:id, :updated_at])
      pagination offset?: true, default_limit: 20, required?: true
    end

    create :open_files do
      accept []

      argument :images, {:array, :binary},
        allow_nil?: false,
        sensitive?: true,
        constraints: [min_length: 1, max_length: 8, nil_items?: false]

      change fn cs, _ -> C.before_transaction(cs, &open_files/1) end
      emit Aldercove.Medication.Signals, :plan_changed, fields: [plan_id: :id]
    end

    update :save_selection do
      require_atomic? false
      accept []

      argument :items, {:array, :map},
        allow_nil?: false,
        sensitive?: true,
        constraints: [max_length: 500, min_length: 1, nil_items?: false]

      change optimistic_lock(:version)
      change fn cs, _ -> save_selection(cs) end, only_when_valid?: true
      emit Aldercove.Medication.Signals, :plan_changed, fields: [plan_id: :id]
    end

    update :review do
      require_atomic? false
      accept []
      argument :index, :integer, allow_nil?: false, constraints: [min: 0]
      argument :fields, :map, allow_nil?: false, sensitive?: true

      argument :decision, :string,
        allow_nil?: false,
        constraints: [match: ~r/\A(confirm|unclear|exclude|add|answer)\z/]

      change optimistic_lock(:version)
      change fn cs, _ -> revise(cs) end, only_when_valid?: true
      emit Aldercove.Medication.Signals, :plan_changed, fields: [plan_id: :id]
    end

    update :assign_patient do
      require_atomic? false
      accept []
      argument :name, :string, sensitive?: true, allow_nil?: false, constraints: [max_length: 200]
      argument :birth, :date, sensitive?: true, allow_nil?: false
      argument :confirmed, :boolean, allow_nil?: false
      validate argument_equals(:confirmed, true)
      change optimistic_lock(:version)

      change fn cs, _ ->
               %{name: name, birth: birth} = cs.arguments

               if is_nil(cs.data.extraction) and ready?(entries(cs.data)) and
                    Date.compare(birth, Date.utc_today()) != :gt do
                 C.force_change_attribute(
                   cs,
                   :patient,
                   seal(%{name: name, birth: birth}, "patient")
                 )
               else
                 C.add_error(cs, field: :patient, message: "incomplete review or invalid date")
               end
             end,
             only_when_valid?: true

      emit Aldercove.Medication.Signals, :plan_assigned, fields: [plan_id: :id]
    end
  end

  policies do
    policy action([:extract_page, :checkpoint]) do
      authorize_if {Aldercove.Medication.Actor, kind: :agent}
    end

    policy action([
             :open_files,
             :save_selection,
             :begin_extraction,
             :control_extraction,
             :finish_page,
             :cancel_extraction,
             :review,
             :learn_name,
             :assign_patient,
             :delete
           ]) do
      authorize_if {Aldercove.Medication.Actor, kind: :reviewer}
    end

    policy action([:delete, :browse]) do
      authorize_if {Aldercove.Allowed, permission: "medication.delete"}
    end

    policy always() do
      authorize_if {Aldercove.Allowed, permission: "medication.review"}
    end
  end

  def extraction(%{extraction: nil}), do: nil
  def extraction(plan), do: open(plan.extraction, "extraction")

  defp set_job(cs, job), do: C.force_change_attribute(cs, :extraction, seal(job, "extraction"))

  defp checkpoint(cs) do
    rows = cs.arguments.rows
    saved = items(cs.data)

    manual = cs.action.name == :finish_page

    with %{"next" => page, "pages" => pages} = job <- extraction(cs.data),
         true <- if(manual, do: job["status"] == "stopped", else: job["status"] != "stopped"),
         true <- length(rows) + length(saved) <= 500,
         true <- Enum.any?(rows, &(!&1["header"])),
         true <-
           Enum.all?(
             rows,
             &(valid_item?(&1) and &1["source"]["page"] == page and !Map.has_key?(&1, "decision"))
           ) do
      cond do
        layout = cs.arguments[:layout] ->
          set_job(cs, Map.merge(job, %{"draft" => rows, "layout" => layout}))

        job["status"] == "paused" ->
          set_job(cs, Map.merge(job, %{"draft" => rows, "proposed" => true}))

        true ->
          job = if manual, do: Map.delete(job, "status"), else: job

          next =
            if page < length(pages),
              do:
                job
                |> Map.drop(~w(draft layout proposed))
                |> Map.put("next", page + 1)
                |> seal("extraction")

          cs
          |> C.force_change_attribute(:review, seal(saved ++ rows, "review"))
          |> C.force_change_attribute(:extraction, next)
      end
    else
      _ -> C.add_error(cs, field: :rows, message: "invalid extraction result")
    end
  end

  def items(plan), do: open(plan.review, "review")

  def indexed_items(plan) do
    plan
    |> items()
    |> Enum.with_index(&Map.put(&1, "original_index", &2))
  end

  def entries(plan), do: Enum.reject(indexed_items(plan), & &1["header"])

  def patient(%{patient: nil}), do: nil
  def patient(plan), do: open(plan.patient, "patient")

  def ready?(items) do
    Enum.any?(items, &(&1["decision"] == "confirm")) and
      Enum.all?(items, &(&1["decision"] in ["confirm", "exclude"]))
  end

  defp seal(data, purpose), do: Secrets.seal(Jason.encode!(data), "medication-" <> purpose)
  defp open(data, purpose), do: data |> Secrets.open("medication-" <> purpose) |> Jason.decode!()

  defp open_files(cs) do
    images = cs.arguments.images

    with true <- Enum.sum(Enum.map(images, &byte_size/1)) <= 20_971_520,
         {:ok, files} <- index_files(images),
         true <- Enum.sum(Enum.map(files, & &1.pages)) <= 10_000 do
      cs
      |> C.force_change_attribute(:images, seal(files, "images"))
      |> C.force_change_attribute(:review, seal([], "review"))
    else
      _ -> C.add_error(cs, field: :images, message: "invalid files")
    end
  end

  defp index_files(images) do
    Enum.reduce_while(images, {:ok, []}, fn bytes, {:ok, files} ->
      case Page.from_bytes(bytes, 1) do
        {:ok, _, count} -> {:cont, {:ok, files ++ [%{pages: count, data: Base.encode64(bytes)}]}}
        _ -> {:halt, :error}
      end
    end)
  end

  def load_page(id, number, token) do
    with {:ok, %__MODULE__{} = plan} <-
           Aldercove.Medication.get_plan(id, actor: token, load: [:images]),
         do: page(plan, number)
  end

  def page(plan, number) when number in 1..10_000 do
    files =
      Enum.map(open(plan.images, "images"), fn
        data when is_binary(data) -> %{"pages" => 1, "data" => data}
        file -> file
      end)

    total = Enum.sum(Enum.map(files, & &1["pages"]))

    if number <= total do
      Enum.reduce_while(files, number, fn %{"pages" => count, "data" => data}, n ->
        if n > count do
          {:cont, n - count}
        else
          result =
            with {:ok, image, _} <- Page.from_bytes(Base.decode64!(data), n),
                 do: {:ok, image, total}

          {:halt, result}
        end
      end)
    else
      {:error, :page}
    end
  end

  def page(_, _), do: {:error, :page}

  defp save_selection(cs) do
    selected = cs.arguments.items

    if is_nil(cs.data.extraction) and Enum.all?(selected, &valid_item?/1) and
         Enum.any?(selected, &(!&1["header"])) do
      old = items(cs.data)
      by_index = old |> Enum.with_index(fn row, i -> {i, row} end) |> Map.new()
      # Each saved decision belongs to one unchanged source, even for identical rows.
      {rows, _} =
        Enum.map_reduce(selected, by_index, fn item, remaining ->
          {original, rest} = Map.pop(remaining, item["original_index"])

          row =
            if original && original["text"] == item["text"] &&
                 original["source"] == item["source"] &&
                 cell_content(original) == cell_content(item) &&
                 original["header"] == item["header"] && original["crop"] == item["crop"] &&
                 (original["fields"] || %{}) == (item["fields"] || %{}) do
              original |> Map.delete("checked") |> Map.merge(Map.take(item, ~w(cells checked)))
            else
              Map.take(item, ~w(text source fields cells crop_id crop header checked))
            end

          {row, rest}
        end)

      cs = C.force_change_attribute(cs, :review, seal(rows, "review"))

      if Enum.map(rows, &content/1) == Enum.map(old, &content/1),
        do: cs,
        else: C.force_change_attribute(cs, :patient, nil)
    else
      C.add_error(cs, field: :items, message: "invalid selection")
    end
  end

  # Acknowledging an OCR warning does not change the medication or its source.
  defp cell_content(%{"cells" => cells}) when is_list(cells),
    do: Enum.map(cells, &Map.delete(&1, "checked"))

  defp cell_content(_), do: nil

  defp content(row), do: row |> Map.delete("checked") |> Map.put("cells", cell_content(row))

  defp valid_item?(%{"source" => source, "text" => text} = item)
       when is_binary(text) and is_map(source) do
    fields = Map.get(item, "fields", %{})

    valid_cells?(item["cells"], source["page"]) and byte_size(text) <= 8000 and
      (Document.valid_source?(source) or (map_size(source) == 1 and source["page"] in 1..10_000)) and
      Draft.valid?(fields) and item["header"] in [nil, true, false] and
      (item["crop_id"] == nil or is_binary(item["crop_id"])) and
      (item["crop"] == nil or
         Document.valid_source?(%{"page" => source["page"], "box" => item["crop"]}))
  end

  defp valid_item?(_), do: false

  defp valid_cells?(nil, _), do: true

  defp valid_cells?(cells, page) when is_list(cells) and length(cells) in 1..160 do
    Enum.all?(cells, fn
      %{"text" => text, "box" => box} = cell ->
        is_binary(text) and byte_size(text) <= 8000 and
          Draft.mapping?(cell["field"]) and
          (is_nil(cell["original"]) or is_binary(cell["original"])) and
          Document.valid_source?(%{"page" => page, "box" => box})

      _ ->
        false
    end)
  end

  defp valid_cells?(_, _), do: false

  defp manual(page), do: %{"source" => %{"page" => page}, "text" => ""}

  defp revise(cs) do
    %{index: index, fields: fields, decision: decision} = cs.arguments
    rows = items(cs.data)
    row = Enum.at(rows, index)
    values = Draft.clean(fields)
    valid = Draft.valid?(values)
    complete = valid and Draft.complete?(values)

    cond do
      not is_nil(cs.data.extraction) or is_nil(row) or row["header"] == true or not valid or
        (decision == "answer" and is_nil(row["question"])) or
          (decision == "confirm" and (not complete or not is_nil(row["question"]))) ->
        C.add_error(cs, field: :fields, message: "incomplete entry")

      decision == "add" and length(rows) >= 500 ->
        C.add_error(cs, field: :index, message: "too many entries")

      true ->
        revised =
          if decision == "add" do
            List.insert_at(rows, index + 1, manual(row["source"]["page"]))
          else
            entry = row |> Map.delete("question") |> Map.put("fields", values)

            entry =
              if decision == "answer",
                do: Map.delete(entry, "decision"),
                else: Map.put(entry, "decision", decision)

            List.replace_at(rows, index, entry)
          end

        cs
        |> C.force_change_attribute(:review, seal(revised, "review"))
        |> C.force_change_attribute(:patient, nil)
    end
  end
end
