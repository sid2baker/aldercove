defmodule Aldercove.EventLabels do
  @moduledoc "Resolve current labels for a page of events using the viewer's Ash permissions."
  use Ash.Resource.Calculation
  require Ash.Query
  alias Aldercove.{Account, Brand, Role, Secrets, Scanning.Document}

  @impl true
  def calculate(events, _, %{actor: actor}) do
    subjects = Enum.group_by(events, &kind(&1.operation), & &1.subject_id)
    accounts = Map.get(subjects, :account, []) ++ Enum.map(events, & &1.actor_id)

    labels = %{
      medication: %{},
      account: lookup(Account, accounts, :email, "email", actor),
      role: lookup(Role, subjects[:role], :name, "role", actor),
      organization: lookup(Brand, subjects[:organization], :name, "brand", actor),
      document: lookup(Document, subjects[:document], :filename, "scan-name", actor)
    }

    Enum.map(events, fn event ->
      kind = kind(event.operation)

      %{
        actor: labels.account[event.actor_id],
        subject: labels[kind][event.subject_id],
        kind: kind
      }
    end)
  end

  defp kind(op) when op in [:plan_changed, :plan_assigned, :case_deleted], do: :medication
  defp kind(:define_role), do: :role
  defp kind(:rename), do: :organization
  defp kind(op) when op in [:document_received, :review_saved, :scan_deleted], do: :document
  defp kind(_), do: :account

  defp lookup(_, nil, _, _, _), do: %{}

  defp lookup(resource, ids, field, purpose, actor) do
    ids = ids |> Enum.reject(&is_nil/1) |> Enum.uniq()
    query = resource |> Ash.Query.filter(id in ^ids) |> Ash.Query.select([:id, field])

    case Ash.read(query, actor: actor, authorize?: true) do
      {:ok, records} ->
        for record <- records,
            value = Map.get(record, field),
            is_binary(value),
            into: %{},
            do: {record.id, Secrets.open(value, purpose)}

      {:error, %Ash.Error.Forbidden{}} ->
        %{}

      {:error, error} ->
        raise error
    end
  end
end
