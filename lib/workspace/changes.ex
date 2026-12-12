defmodule Workspace.Changes do
  @moduledoc "Signal committed changes to affected views. Never publish account or form data."
  alias Workspace.PubSub

  def subscribe(topic), do: Phoenix.PubSub.subscribe(PubSub, "workspace:#{topic}")

  def subscribe_account(id), do: subscribe("account:#{id}")

  def publish({:ok, {:unchanged, value}}, _, _), do: {:ok, value}
  def publish({:error, _} = error, _, _), do: error

  def publish({:ok, _} = result, permission, account_id) do
    cond do
      permission in [{:account, :manage}, :password] ->
        Phoenix.PubSub.broadcast(PubSub, "workspace:account:#{account_id}", :recheck_session)

      permission in [{:users, :disable}, {:roles, :manage}, {:roles, :assign}] ->
        recheck_sessions()

      true ->
        :ok
    end

    for topic <- affected(permission) do
      message = if topic == :branding, do: :branding_changed, else: :administration_changed
      Phoenix.PubSub.broadcast_from(PubSub, self(), "workspace:#{topic}", message)
    end

    result
  end

  def recheck_sessions do
    Phoenix.PubSub.broadcast(PubSub, "workspace:sessions", :recheck_session)
  end

  # Pending accounts count towards role totals.
  defp affected({:users, action}) when action in [:invite, :revoke], do: [:users, :roles, :audit]
  defp affected({:users, _}), do: [:users, :audit]
  defp affected({:roles, _}), do: [:users, :roles, :audit]
  defp affected({:account, :manage}), do: [:users, :audit]
  defp affected({:branding, :manage}), do: [:branding, :audit]
  defp affected(:password), do: [:users, :audit]
  defp affected(_), do: [:audit]
end
