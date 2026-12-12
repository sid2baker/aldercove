defmodule Workspace.Audit do
  @moduledoc "Administrative history committed with each change. Omit all free-form input."
  import Ecto.Query
  require Logger
  alias Workspace.{Access, Audit.Event, Repo}

  @page_size 30

  def record!(actor_id, action, subject_id, details \\ %{}) do
    event =
      Repo.insert!(%Event{
        actor_id: actor_id,
        action: action,
        subject_id: subject_id,
        details: details
      })

    # CLI actions have no actor and keep stdout reserved for command output.
    if actor_id do
      Logger.info("Audit event recorded",
        event: action,
        audit_id: event.id,
        actor_id: actor_id,
        subject_id: subject_id
      )
    end

    event
  end

  def list(actor, page, action) do
    with :ok <- Access.authorize(actor, {:audit, :view}) do
      query = if action == "", do: Event, else: where(Event, [e], e.action == ^action)
      total = Repo.aggregate(query, :count)
      pages = max(1, ceil(total / @page_size))
      page = min(pages, max(1, page))

      rows =
        Repo.all(
          from e in query,
            order_by: [desc: e.id],
            limit: @page_size,
            offset: ^((page - 1) * @page_size)
        )

      {:ok, %{rows: rows, page: page, pages: pages, total: total}}
    end
  end
end
