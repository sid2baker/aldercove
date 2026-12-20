defmodule Aldercove.Scanning.RecognitionAgent do
  @moduledoc "Serialize requests to the local OCR worker. Results belong to the caller only."
  require Logger
  use Jido.Agent, name: "scan_recognition"

  state do
    schema(Jido.Joi.object(%{}))
  end

  routes do
    signal_source("/aldercove/scanning")

    route "scan.recognize", Aldercove.Scanning.Jido.Recognize, as: :recognize do
      state(:unchanged)
      reply("scan.recognized", from: output())
    end
  end

  @id "scan-recognition"

  def child_spec(_) do
    Jido.AgentServer.child_spec(
      jido: Aldercove.Agents,
      agent: __MODULE__.instantiate!(id: @id),
      turn_timeout: 90_000
    )
    |> Supervisor.child_spec(restart: :permanent)
  end

  def recognize(id, page, rect, token) do
    with {:ok, context} <- AshJido.ActorScope.caller_context(token, nil),
         pid when is_pid(pid) <- Jido.whereis_agent(Aldercove.Agents, @id),
         {:ok, signal} <- __MODULE__.recognize_signal(%{id: id, page: page, rect: rect}),
         {:ok, %{status: :committed, reply: %{data: %{result: items}}}} when is_list(items) <-
           Jido.AgentServer.call(pid, signal,
             context: context,
             admission_timeout: 30_000,
             timeout: 95_000
           ) do
      {:ok, items}
    else
      nil -> failure(:unavailable)
      {:error, :admission_timeout} -> failure(:busy)
      {:ok, %{status: :timed_out}} -> failure(:timeout)
      {:ok, %{error: %{details: %{reason: reason}}}} when is_atom(reason) -> failure(reason)
      _ -> failure(:recognition_failed)
    end
  catch
    :exit, {:timeout, _} -> failure(:timeout)
    :exit, _ -> failure(:unavailable)
  end

  defp failure(reason) do
    Logger.warning("Scan recognition failed (#{reason})")
    {:error, reason}
  end
end
