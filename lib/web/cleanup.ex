defmodule Aldercove.Web.Cleanup do
  use Phoenix.LiveComponent
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.{Cleanup, Scanning.Document}

  def mount(socket), do: {:ok, assign(socket, pending: nil, message: nil, admin: false)}

  def update(%{selection: selection}, socket), do: {:ok, preview(socket, selection)}
  def update(assigns, socket), do: {:ok, assign(socket, assigns)}

  def handle_event("single", %{"id" => id}, socket), do: {:noreply, preview(socket, [id])}

  def handle_event("before", %{"date" => value}, socket),
    do: {:noreply, preview(socket, {:before, value})}

  def handle_event("cancel", _, socket),
    do: {:noreply, assign(socket, pending: nil, message: nil)}

  def handle_event(
        "confirm",
        %{"ref" => ref},
        %{assigns: %{pending: %{ref: ref, rows: rows}}} = socket
      ) do
    message =
      case Cleanup.delete(rows, socket.assigns.token) do
        :ok -> gettext("Deleted (%{count})", count: length(rows))
        :error -> gettext("Nothing was deleted. Check access and review the selection again.")
      end

    {:noreply, assign(socket, pending: nil, message: message)}
  end

  def handle_event(_, _, socket), do: {:noreply, socket}

  defp preview(socket, selection) do
    %{resource: resource, token: token} = socket.assigns

    case Cleanup.preview(resource, selection, token) do
      {:ok, []} ->
        assign(socket, pending: nil, message: gettext("No matching records."))

      {:ok, rows} ->
        date =
          case selection do
            {:before, date} -> date
            _ -> nil
          end

        assign(socket, pending: %{ref: Ash.UUID.generate(), rows: rows, date: date}, message: nil)

      _ ->
        assign(socket, pending: nil, message: gettext("Check your selection and permissions."))
    end
  end

  defp title(%Document{} = row), do: Document.name(row)
  defp title(row), do: gettext("Case %{id}", id: String.slice(row.id, 0, 8))

  def render(assigns) do
    ~H"""
    <div id={@id} class="cleanup">
      <form :if={@admin} phx-submit="before" phx-target={@myself}>
        <label>{if @resource == Document, do: gettext("Received before (UTC)"), else: gettext("Last updated before (UTC)")}
          <input type="date" name="date" max={Date.utc_today()} required/>
        </label>
        <button>{gettext("Review for deletion")}</button>
      </form>
      <p :if={@message} role="status">{@message}</p>
      <.focus_wrap :if={@pending} id={@id <> "-dialog"} class="delete-overlay" phx-window-keydown="cancel" phx-key="Escape" phx-target={@myself}>
        <section role="alertdialog" aria-modal="true" aria-labelledby={@id <> "-title"}>
          <h2 id={@id <> "-title"}>{if @resource == Document, do: gettext("Delete scans"), else: gettext("Delete medication cases")} ({length(@pending.rows)})</h2>
          <p :if={@pending.date}>{gettext("Before %{date} at midnight UTC", date: @pending.date)}</p>
          <ul><li :for={row <- Enum.take(@pending.rows, 10)}>{title(row)}</li></ul>
          <p :if={length(@pending.rows)>10}>{gettext("And %{count} more.", count: length(@pending.rows)-10)}</p>
          <p>{if @resource == Document, do: gettext("Original files and scan reviews will be deleted. Medication cases will remain."), else: gettext("Case files, reviews and patient assignments will be deleted. Inbox scans will remain.")}</p>
          <strong>{gettext("This cannot be undone.")}</strong>
          <div>
            <button type="button" phx-click="cancel" phx-target={@myself}>{gettext("Cancel")}</button>
            <button type="button" class="danger" phx-click="confirm" phx-target={@myself} phx-value-ref={@pending.ref} phx-disable-with={gettext("Deleting…")}>{gettext("Delete permanently")}</button>
          </div>
        </section>
      </.focus_wrap>
    </div>
    """
  end
end
