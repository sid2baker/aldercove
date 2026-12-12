defmodule Workspace.Access do
  @moduledoc """
  Admins receive every known action. Members can manage their own account
  and receive the union of their custom roles. Only setup can create the owner.
  """
  alias Workspace.Accounts.User
  alias Workspace.Repo

  @type permission :: {feature :: atom(), action :: atom()}

  @built_in [account: [:view, :manage], branding: [:view, :manage]]
  @member_grants ~w(account.view account.manage)
  @catalog [
    users: [:view, :invite, :revoke, :disable, :reset],
    roles: [:view, :manage, :assign],
    audit: [:view]
  ]

  @keys for {feature, actions} <- @built_in ++ @catalog,
            action <- actions,
            into: %{},
            do: {{feature, action}, "#{feature}.#{action}"}
  @prerequisites Map.new(@keys, fn {{feature, action}, key} ->
                   required =
                     case {feature, action} do
                       {_, :view} -> []
                       {:roles, :assign} -> ["roles.view", "users.view"]
                       _ -> ["#{feature}.view"]
                     end

                   {key, required}
                 end)

  @custom_keys for {feature, actions} <- @catalog,
                   action <- actions,
                   do: Map.fetch!(@keys, {feature, action})

  def catalog, do: @catalog
  def key(permission), do: Map.fetch!(@keys, permission)
  def prerequisites(permission), do: Map.fetch!(@prerequisites, key(permission))

  def valid_grants?(keys) do
    Enum.all?(keys, fn key ->
      key in @custom_keys and @prerequisites[key] -- keys == []
    end)
  end

  @spec allowed?(User.t() | nil, permission()) :: boolean()
  def allowed?(%User{id: id} = user, permission) when is_integer(id) do
    with true <- User.active?(user),
         {:ok, key} <- Map.fetch(@keys, permission) do
      grants = grants(user)
      key in grants and @prerequisites[key] -- grants == []
    else
      _ -> false
    end
  end

  def allowed?(_, _), do: false

  @type base_role :: :admin | :member
  @spec base_role(User.t()) :: base_role()
  def base_role(%User{kind: kind}) when kind in [:owner, :admin], do: :admin
  def base_role(%User{kind: :member}), do: :member

  def grants(%User{kind: kind}) when kind in [:owner, :admin], do: Map.values(@keys)

  def grants(%User{kind: :member, roles: roles}) when is_list(roles) do
    keys = roles |> Enum.flat_map(& &1.permissions) |> Enum.filter(&(&1 in @custom_keys))
    @member_grants ++ Enum.uniq(keys)
  end

  def grants(%User{kind: :member}), do: @member_grants
  def grants(_), do: []

  def includes?(actor, keys), do: keys -- grants(actor) == []

  def can_manage?(actor, target) do
    target.kind in [:admin, :member] and actor.id != target.id and
      includes?(actor, grants(target))
  end

  @spec authorize(User.t() | nil, permission()) :: :ok | {:error, :forbidden}
  def authorize(actor, permission) do
    if allowed?(actor, permission), do: :ok, else: {:error, :forbidden}
  end

  @doc "Return success from a change callback without notifying subscribers."
  def unchanged(value), do: {:ok, {:unchanged, value}}

  @doc "Read current grants under the same SQLite write lock as the change."
  def change(actor, permission, fun) do
    with :ok <- authorize(actor, permission) do
      Repo.transact(fn ->
        current = Repo.get(User, actor.id) |> Repo.preload(:roles)
        with :ok <- authorize(current, permission), do: fun.(current)
      end)
      |> Workspace.Changes.publish(permission, actor.id)
    end
  end
end
