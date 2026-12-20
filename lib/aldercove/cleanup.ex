defmodule Aldercove.Cleanup do
  @moduledoc "Freeze the records and versions shown for confirmation before deleting them together."
  require Ash.Query
  alias Aldercove.{Scanning.Document, Medication.Plan}

  def preview(resource, selection, token) when resource in [Document, Plan] do
    fields = if resource == Document, do: [:id, :version, :filename], else: [:id, :version]
    query = Ash.Query.select(resource, fields)

    with true <- Ash.can?({resource, :browse}, token),
         {:ok, query} <- narrow(query, selection),
         {:ok, rows} <- Ash.read(query, actor: token) do
      {:ok, rows}
    else
      _ -> {:error, :invalid}
    end
  end

  defp narrow(query, :all), do: {:ok, query}
  defp narrow(query, ids) when is_list(ids), do: {:ok, Ash.Query.filter(query, id in ^ids)}

  defp narrow(query, {:all_except, ids}) when is_list(ids),
    do: {:ok, Ash.Query.filter(query, id not in ^ids)}

  defp narrow(query, {:before, value}) when is_binary(value) do
    with {:ok, date} <- Date.from_iso8601(value),
         true <- Date.compare(date, Date.utc_today()) != :gt do
      cutoff = DateTime.new!(date, ~T[00:00:00.000000], "Etc/UTC")
      field = if query.resource == Document, do: :received_at, else: :updated_at
      {:ok, Ash.Query.filter(query, ^Ash.Expr.ref(field) < ^cutoff)}
    end
  end

  defp narrow(_, _), do: :error

  def delete([%resource{} | _] = rows, token) when resource in [Document, Plan] do
    result =
      Ash.transact(resource, fn ->
        Enum.reduce_while(rows, :ok, fn row, :ok ->
          case Ash.destroy(row, action: :delete, actor: token) do
            :ok -> {:cont, :ok}
            {:error, _} -> {:halt, {:error, :failed}}
          end
        end)
      end)

    case result do
      {:ok, _} ->
        Phoenix.PubSub.broadcast(
          Aldercove.PubSub,
          "scans",
          {:deleted, resource, Enum.map(rows, & &1.id)}
        )

        :ok

      _ ->
        :error
    end
  end
end
