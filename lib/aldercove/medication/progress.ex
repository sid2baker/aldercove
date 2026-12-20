defmodule Aldercove.Medication.Progress do
  @moduledoc "Transient extraction events carry geometry and counts. Text stays in the authorized plan."
  alias Aldercove.Medication.ExtractionAgent

  def latest(%{id: id, version: version}) do
    case :ets.lookup(__MODULE__, id) do
      [{_, ^version, activity}] -> activity
      _ -> %{}
    end
  end

  def clear(id), do: :ets.delete(__MODULE__, id)

  defp publish(id, version, event) do
    previous = latest(%{id: id, version: version})

    activity =
      case event do
        {:layout, layout} ->
          %{stage: :reading, layout: layout}

        {:cell, index, total, box} ->
          Map.merge(previous, %{stage: :reading, index: index, total: total, box: box})

        {:retry, box} ->
          Map.merge(previous, %{stage: :retry, box: box})

        {:model, count} ->
          %{stage: :model, count: count}

        stage ->
          %{stage: stage}
      end

    :ets.insert(__MODULE__, {id, version, activity})
    ExtractionAgent.notify(id, {:stage, version, activity})
  end

  def interrupt(id, version) do
    Phoenix.PubSub.broadcast(Aldercove.PubSub, "interrupt:" <> id, {:interrupt, version})
  end

  def track({id, version, actor}, fun) do
    topic = "interrupt:" <> id
    Phoenix.PubSub.subscribe(Aldercove.PubSub, topic)

    try do
      # Check after subscribing so a stop between flow steps cannot be missed.
      case Aldercove.Medication.get_plan(id, actor: actor) do
        {:ok, %{version: ^version}} -> :ok
        _ -> throw(:interrupted)
      end

      fun.(fn event ->
        receive do
          {:interrupt, newer} when newer > version -> throw(:interrupted)
        after
          0 -> publish(id, version, event)
        end
      end)
    catch
      :interrupted -> {:error, :interrupted}
    after
      Phoenix.PubSub.unsubscribe(Aldercove.PubSub, topic)
    end
  end
end
