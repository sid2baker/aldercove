defmodule Workspace.Roles do
  @moduledoc "Manage custom grants and assign them alongside a fixed base role."
  import Ecto.Query
  alias Workspace.{Access, Accounts.User, Audit, Repo, Roles.Role}

  def base_roles(actor) do
    with :ok <- Access.authorize(actor, {:roles, :view}) do
      counts = Repo.all(from u in User, group_by: u.kind, select: {u.kind, count()}) |> Map.new()

      {:ok,
       [
         %{id: :admin, member_count: Map.get(counts, :owner, 0) + Map.get(counts, :admin, 0)},
         %{id: :member, member_count: Map.get(counts, :member, 0)}
       ]}
    end
  end

  def list(actor) do
    with :ok <- Access.authorize(actor, {:roles, :view}) do
      counts =
        Repo.all(
          from ur in "user_roles",
            group_by: ur.role_id,
            select: {ur.role_id, count(ur.user_id)}
        )
        |> Map.new()

      {:ok, Enum.map(all(), &%{&1 | member_count: Map.get(counts, &1.id, 0)})}
    end
  end

  defp all, do: Repo.all(Role) |> Enum.sort_by(&Role.normalize_name(&1.name))

  def get(actor, id) do
    with :ok <- Access.authorize(actor, {:roles, :view}), do: fetch(id)
  end

  defp fetch(id) do
    case Repo.get(Role, id) do
      nil -> {:error, :not_found}
      role -> {:ok, role}
    end
  end

  def create(actor, attrs) do
    Access.change(actor, {:roles, :manage}, fn current ->
      save(current, %Role{}, attrs)
    end)
  end

  def update(actor, id, version, attrs) do
    Access.change(actor, {:roles, :manage}, fn current ->
      with {:ok, role} <- editable(current, id, version), do: save(current, role, attrs)
    end)
  end

  defp editable(actor, id, version) do
    with {:ok, role} <- fetch(id) do
      cond do
        not Access.includes?(actor, role.permissions) -> {:error, :forbidden}
        role.version != version -> {:error, :stale}
        true -> {:ok, role}
      end
    end
  end

  defp save(actor, role, attrs) do
    changes = Role.changeset(role, attrs)
    keys = Ecto.Changeset.get_field(changes, :permissions)

    cond do
      not changes.valid? ->
        {:error, changes}

      not Access.includes?(actor, keys) ->
        {:error, :forbidden}

      changes.changes == %{} ->
        Access.unchanged(role)

      true ->
        changes = if role.id, do: Ecto.Changeset.optimistic_lock(changes, :version), else: changes

        with {:ok, saved} <- Repo.insert_or_update(changes) do
          event = if role.id, do: "role.updated", else: "role.created"

          Audit.record!(actor.id, event, saved.id, %{
            added: saved.permissions -- role.permissions,
            removed: role.permissions -- saved.permissions,
            fields: Map.keys(Map.take(changes.changes, [:name, :description])),
            version: saved.version
          })

          {:ok, saved}
        end
    end
  end

  def delete(actor, id, version) do
    Access.change(actor, {:roles, :manage}, fn current ->
      with {:ok, role} <- editable(current, id, version) do
        if Repo.exists?(from ur in "user_roles", where: ur.role_id == ^id) do
          {:error, :in_use}
        else
          Repo.delete!(role)
          Audit.record!(current.id, "role.deleted", id, %{removed: role.permissions})
          {:ok, :deleted}
        end
      end
    end)
  end

  def assignment(actor, id) do
    with :ok <- Access.authorize(actor, {:roles, :assign}),
         {:ok, user} <- target(actor, id) do
      choices = Enum.filter(all(), &Access.includes?(actor, &1.permissions))

      {:ok,
       %{
         id: id,
         email: user.email,
         version: user.version,
         base_role: Access.base_role(user),
         can_change_base_role: Access.base_role(actor) == :admin,
         selected: Enum.map(user.roles, & &1.id),
         roles: choices
       }}
    end
  end

  @doc "Check the selected role versions and the target account under the same write lock."
  def assign(actor, id, version, roles, base_role \\ nil) when is_list(roles) do
    expected = Map.new(roles, &{&1.id, &1.version})
    ids = Map.keys(expected)

    Access.change(actor, {:roles, :assign}, fn current ->
      with {:ok, user} <- target(current, id) do
        kind = if is_nil(base_role), do: user.kind, else: base_role
        previous = Enum.map(user.roles, & &1.id)
        selected = Repo.all(from r in Role, where: r.id in ^ids)

        cond do
          user.version != version ->
            {:error, :stale}

          kind not in [:member, :admin] or
              (kind != user.kind and Access.base_role(current) != :admin) ->
            {:error, :forbidden}

          Map.new(selected, &{&1.id, &1.version}) != expected ->
            {:error, :stale}

          not Enum.all?(selected, &Access.includes?(current, &1.permissions)) ->
            {:error, :forbidden}

          kind == user.kind and Enum.sort(ids) == Enum.sort(previous) ->
            Access.unchanged(:assigned)

          true ->
            removed = previous -- ids
            added = ids -- previous

            Repo.delete_all(
              from ur in "user_roles", where: ur.user_id == ^id and ur.role_id in ^removed
            )

            Repo.insert_all("user_roles", Enum.map(added, &%{user_id: id, role_id: &1}))
            save_assignment!(current, user, kind, %{added: added, removed: removed})

            {:ok, :assigned}
        end
      end
    end)
  end

  defp save_assignment!(actor, user, kind, details) do
    # A recovery link issued by a previous operator must not survive a promotion.
    fields = if user.password_hash, do: [code_hash: nil, code_expires_at: nil], else: []

    user
    |> Ecto.Changeset.change([{:kind, kind} | fields])
    |> Ecto.Changeset.optimistic_lock(:version)
    |> Repo.update!(force: true)

    details =
      if user.kind == kind,
        do: details,
        else: Map.merge(details, %{from: user.kind, to: kind})

    Audit.record!(actor.id, "user.roles", user.id, details)
  end

  defp target(actor, id) do
    case Repo.get(User, id) |> Repo.preload(:roles) do
      nil -> {:error, :not_found}
      user -> if Access.can_manage?(actor, user), do: {:ok, user}, else: {:error, :forbidden}
    end
  end
end
