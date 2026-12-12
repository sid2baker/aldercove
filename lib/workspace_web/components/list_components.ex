defmodule WorkspaceWeb.ListComponents do
  @moduledoc "Server-rendered tables with optional local filters, search and paging."
  use Phoenix.Component
  import WorkspaceWeb.Icons

  def table_state(params, filters \\ []) do
    status =
      Enum.find_value(filters, "all", fn {key, _} ->
        if to_string(key) == params["status"], do: to_string(key)
      end)

    page =
      case WorkspaceWeb.AdminParams.id(params["page"]) do
        {:ok, page} -> page
        _ -> 1
      end

    %{status: status, page: page}
  end

  attr :label, :string, required: true
  attr :rows, :any, required: true
  attr :total, :integer
  attr :state, :map, default: nil
  attr :empty, :string, default: "Keine Einträge."
  attr :id, :string, default: nil
  attr :filters, :list, default: []
  attr :counts, :map, default: %{}
  attr :search, :boolean, default: false
  attr :page_size, :integer, default: 20

  slot :col, required: true do
    attr :label, :string, required: true
    attr :wide, :boolean
  end

  def table(assigns) do
    assigns =
      assigns
      |> assign_new(:total, fn -> length(assigns.rows) end)
      |> assign(:stream?, match?(%Phoenix.LiveView.LiveStream{}, assigns.rows))

    ~H"""
    <div
      class="table-region"
      id={@id && "#{@id}-region"}
      phx-hook={@state && "Table"}
      data-page-size={@page_size}
      data-page={@state && @state.page}
      data-status={@state && @state.status}
    >
      <div :if={@filters != [] or @search} class="table-tools">
        <div
          :if={@filters != []}
          class="filters"
          role="group"
          aria-label="Nach Status filtern"
          aria-controls={@id}
        >
          <button type="button" data-filter="all" aria-pressed={to_string(@state.status == "all")}>Alle
          <span>{@total}</span></button>
          <button
            :for={{status, item} <- @filters}
            type="button"
            data-filter={status}
            aria-pressed={to_string(@state.status == to_string(status))}
            disabled={!@counts[status]}
          >
            {item.label} <span>{@counts[status] || 0}</span>
          </button>
        </div>
        <select
          :if={@filters != []}
          class="control filter-select"
          aria-label="Nach Status filtern"
          aria-controls={@id}
          data-filter-select
        >
          <option value="all">Alle ({@total})</option>
          <option
            :for={{status, item} <- @filters}
            value={status}
            selected={@state.status == to_string(status)}
            disabled={!@counts[status]}
          >
            {item.label} ({@counts[status] || 0})
          </option>
        </select>
        <label :if={@search} class="table-search">
          <.icon name={:search} />
          <input
            type="search"
            class="control"
            aria-label={"#{@label} durchsuchen"}
            placeholder="Suchen"
            aria-controls={@id}
            autocomplete="off"
            data-search
          />
        </label>
      </div>
      <div class="table-scroll">
        <table class="data-table" aria-label={@label} id={@id}>
          <thead>
            <tr>
              <th :for={col <- @col} scope="col" class={col[:wide] && "wide"}>{col.label}</th>
            </tr>
          </thead>
          <tbody :if={@total == 0} id={@id && "#{@id}-empty"}>
            <tr>
              <td class="empty-state" colspan={length(@col)}>{@empty}</td>
            </tr>
          </tbody>
          <tbody id={@id && "#{@id}-rows"} phx-update={@stream? && "stream"}>
            <tr
              :for={{id, row} <- if @stream?, do: @rows, else: Enum.map(@rows, &{nil, &1})}
              id={id}
              data-row
            >
              <td :for={col <- @col} data-label={col.label} class={col[:wide] && "wide"}>
                {render_slot(col, row)}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
      <p :if={@search} hidden data-no-results role="status">Keine Treffer.</p>
      <div :if={@total > @page_size} class="pagination" hidden data-pages>
        <button type="button" class="button" data-variant="text" data-prev>Zurück</button>
        <span aria-live="polite"></span>
        <button type="button" class="button" data-variant="text" data-next>Weiter</button>
      </div>
    </div>
    """
  end
end
