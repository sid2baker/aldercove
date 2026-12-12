defmodule Workspace.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      Workspace.Repo,
      {Ecto.Migrator, repos: [Workspace.Repo], skip: is_nil(System.get_env("RELEASE_NAME"))},
      %{id: :verify_data_key, start: {__MODULE__, :verify_data_key, []}},
      {Phoenix.PubSub, name: Workspace.PubSub},
      WorkspaceWeb.RateLimit,
      WorkspaceWeb.Endpoint
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: Workspace.Supervisor)
  end

  @doc false
  def verify_data_key do
    Workspace.Repo.verify_key!()
    :ignore
  end

  @impl true
  def config_change(changed, _new, removed) do
    WorkspaceWeb.Endpoint.config_change(changed, removed)
  end
end
