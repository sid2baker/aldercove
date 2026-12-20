defmodule Aldercove.Agents do
  use Jido, otp_app: :aldercove, namespace: "aldercove"
end

defmodule Aldercove.AgentSupervisor do
  use Supervisor

  def start_link(_), do: Supervisor.start_link(__MODULE__, [], name: __MODULE__)

  @impl true
  def init(_) do
    Supervisor.init([Aldercove.Agents, Aldercove.Scanning.RecognitionAgent],
      strategy: :rest_for_one
    )
  end
end

defmodule Aldercove.AgentActor do
  @moduledoc "Pass only a session reference to Jido. Ash checks current access at execution."
  @behaviour AshJido.ActorScope
  alias Aldercove.Session
  require Ash.Query

  @impl true
  def reference(token, _) when is_binary(token) do
    query =
      Session
      |> Ash.Query.filter(digest == ^Aldercove.Secrets.digest(token))
      |> Ash.Query.select([:id])

    case Ash.read_one(query, authorize?: false) do
      {:ok, %Session{id: id}} -> {:ok, %{type: "session", id: id}}
      _ -> {:error, :unauthorized}
    end
  end

  def reference(_, _), do: {:error, :unauthorized}

  @impl true
  def resolve_actor(%{type: "session", id: id}, _) do
    Session
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.select([:id])
    |> Ash.read_one(authorize?: false)
  end

  def resolve_actor(_, _), do: {:error, :unauthorized}
end
