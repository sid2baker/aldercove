defmodule Aldercove.Medication.ExtractionAgent do
  @moduledoc "One transient Jido agent per active case. SQLite owns the queue."
  use Jido.Agent, name: "medication_extraction_agent"
  alias Aldercove.Agents

  state do
    schema(Jido.Joi.object(%{}))
  end

  routes do
    signal_source("/aldercove/medication")

    route "medication.extract", Aldercove.Medication.Jido.ExtractPage, as: :extract do
      state(:unchanged)
      reply("medication.progress", from: output())
    end
  end

  def topic(id), do: "extraction:" <> id

  def notify(id, event),
    do: Phoenix.PubSub.broadcast(Aldercove.PubSub, topic(id), {:extraction, id, event})

  def start(plan, token) do
    with {:ok, context} <- AshJido.ActorScope.caller_context(token, nil) do
      id = plan.id
      version = plan.version

      Task.Supervisor.start_child(Aldercove.Extractions, fn ->
        case Jido.start_agent(Agents, __MODULE__, id: agent_id(id), turn_timeout: 180_000) do
          {:ok, pid} ->
            try do
              process(pid, id, version, context)
            after
              Aldercove.Medication.Progress.clear(id)
              Jido.stop_agent(Agents, pid)
              notify(id, :ended)
            end

          _ ->
            :already_running
        end
      end)
    end
  end

  def active?(id), do: is_pid(Jido.whereis_agent(Agents, agent_id(id)))
  defp agent_id(id), do: "medication-" <> id

  defp process(pid, id, version, context) do
    with {:ok, signal} <- __MODULE__.extract_signal(%{id: id, version: version}),
         {:ok, %{status: :committed, reply: %{data: %{result: "next"}}}} <-
           Jido.AgentServer.call(pid, signal, context: context, timeout: 185_000) do
      notify(id, :changed)

      with {:ok, actor} <- AshJido.ActorScope.actor(context.ash),
           {:ok, plan} <- Aldercove.Medication.get_plan(id, actor: actor),
           %{} = job <- Aldercove.Medication.Plan.extraction(plan),
           nil <- job["status"] do
        process(pid, id, plan.version, context)
      else
        _ -> :stop
      end
    else
      _ -> :stop
    end
  end
end
