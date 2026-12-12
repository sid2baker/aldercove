defmodule Workspace.RolesTest do
  use Workspace.DataCase
  alias Workspace.{Access, Accounts, Audit, Changes, Roles}
  alias Workspace.Accounts.User

  @email "member@example.org"
  @password "private example phrase"

  setup do
    {:ok, setup} = Accounts.issue_admin_code(:setup)
    {:ok, owner_id} = Accounts.set_password(:setup, attrs("admin@example.org", setup))
    owner = Repo.get!(User, owner_id)
    {:ok, %{code: code}} = Accounts.invite(owner, @email)
    {:ok, _} = Accounts.set_password(:register, attrs(@email, code))
    {:ok, {member, token}} = Accounts.log_in(@email, @password)
    %{owner: owner, member: member, token: token}
  end

  test "setup owns the admin role, new members get self-service only and promotions are explicit",
       c do
    assert Access.base_role(c.owner) == :admin
    assert Access.base_role(c.member) == :member
    assert Access.grants(c.member) == ~w(account.view account.manage)

    assert {:ok, [%{id: :admin, member_count: 1}, %{id: :member, member_count: 1}]} =
             Roles.base_roles(c.owner)

    assert {:error, :forbidden} = Roles.base_roles(c.member)
    assert {:error, :forbidden} = Roles.assign(c.owner, c.member.id, c.member.version, [], :owner)

    {:ok, %{code: reset}} = Accounts.issue_recovery(c.owner, c.member.id, c.member.version)
    {:ok, member} = Roles.assignment(c.owner, c.member.id)
    assert member.base_role == :member and member.can_change_base_role
    assert {:ok, :assigned} = Roles.assign(c.owner, member.id, member.version, [], :admin)
    admin = Accounts.current_user(c.token)
    assert Access.base_role(admin) == :admin
    assert Access.grants(admin) == Access.grants(c.owner)
    assert {:error, :invalid_code} = Accounts.set_password(:recover, attrs(@email, reset))
    assert {:error, :forbidden} = Roles.assign(admin, c.owner.id, c.owner.version, [], :member)
    assert {:error, :forbidden} = Roles.assign(admin, admin.id, admin.version, [], :member)
    assert {:ok, %{rows: [event]}} = Audit.list(admin, 1, "user.roles")
    assert %{"from" => "member", "to" => "admin"} = event.details
    assert {:ok, :assigned} = Roles.assign(c.owner, admin.id, admin.version, [], :member)
    assert Access.grants(Accounts.current_user(c.token)) == ~w(account.view account.manage)
  end

  test "custom roles cannot impersonate or confer administrative authority", c do
    assert {:error, %Ecto.Changeset{}} = Roles.create(c.owner, role(" Admin ", ["users.view"]))
    assert {:error, %Ecto.Changeset{}} = Roles.create(c.owner, role("Team", ["branding.manage"]))

    keys =
      for {feature, actions} <- Access.catalog(),
          action <- actions,
          do: Access.key({feature, action})

    {:ok, role} = Roles.create(c.owner, role("Team", keys))
    {:ok, _} = Roles.assign(c.owner, c.member.id, c.member.version, [role])
    operator = Accounts.current_user(c.token)
    refute Access.allowed?(operator, {:branding, :manage})
    {:ok, _} = Accounts.invite(c.owner, "pending@example.org")
    user = Repo.get_by!(User, email_lookup: User.email_lookup("pending@example.org"))
    assert {:error, :forbidden} = Roles.assign(operator, user.id, user.version, [], :admin)
    assert {:ok, _} = Roles.assign(c.owner, user.id, user.version, [], :admin)
    assert {:error, :forbidden} = Roles.assignment(operator, user.id)
  end

  test "roles combine on the next request and revoked grants cannot be reused", c do
    {:ok, first} = Roles.create(c.owner, role("Team", ["users.view", "users.invite"]))
    {:ok, second} = Roles.create(c.owner, role("Archiv", ["audit.view"]))

    assert {:ok, :assigned} =
             Roles.assign(c.owner, c.member.id, c.member.version, [first, second])

    granted = Accounts.current_user(c.token)
    assert Access.allowed?(granted, {:users, :invite})
    refute Access.allowed?(granted, {:users, :revoke})
    assert {:ok, _} = Audit.list(granted, 1, "")
    assert {:error, :stale} = Roles.assign(c.owner, c.member.id, c.member.version, [])
    assert {:error, :in_use} = Roles.delete(c.owner, first.id, first.version)
    assert {:ok, _} = Roles.update(c.owner, first.id, first.version, role("Team", ["users.view"]))

    assert {:error, :stale} =
             Roles.update(c.owner, first.id, first.version, role("Old", ["audit.view"]))

    assert {:error, :forbidden} = Accounts.invite(granted, "other@example.org")
    assert {:ok, :assigned} = Roles.assign(c.owner, granted.id, granted.version, [])
    assert {:ok, :deleted} = Roles.delete(c.owner, second.id, second.version)
    assert {:error, :forbidden} = Audit.list(Accounts.current_user(c.token), 1, "")
    assert {:ok, %{rows: [removed, added]}} = Audit.list(c.owner, 1, "user.roles")
    assert removed.actor_id == c.owner.id
    assert removed.subject_id == granted.id
    assert Enum.sort(removed.details["removed"]) == Enum.sort(added.details["added"])
  end

  test "only known, complete and delegable grants are accepted", c do
    for keys <- [
          ["unknown.view"],
          ["account.view"],
          ["users.invite"],
          ["roles.view", "roles.assign"]
        ] do
      assert {:error, changeset} = Roles.create(c.owner, role("Test", keys))
      assert changeset.errors[:permissions]
    end

    {:ok, limited} =
      Roles.create(
        c.owner,
        role("Leitung", ["roles.view", "roles.manage", "users.view", "roles.assign"])
      )

    {:ok, privileged} = Roles.create(c.owner, role("Archiv", ["audit.view"]))
    assert {:error, %Ecto.Changeset{}} = Roles.create(c.owner, role(" ARCHIV ", ["audit.view"]))
    {:ok, _} = Roles.assign(c.owner, c.member.id, c.member.version, [limited])
    actor = Accounts.current_user(c.token)
    assert {:error, :forbidden} = Roles.create(actor, role("Test", ["audit.view"]))

    assert {:error, :forbidden} =
             Roles.update(actor, privileged.id, privileged.version, role("Test", ["users.view"]))

    assert {:error, :forbidden} = Roles.assignment(actor, actor.id)
    assert {:error, :forbidden} = Roles.assign(actor, c.owner.id, c.owner.version, [])
    {:ok, _} = Accounts.invite(c.owner, "pending@example.org")
    pending = Repo.get_by!(User, email_lookup: User.email_lookup("pending@example.org"))

    assert {:error, :forbidden} =
             Roles.assign(actor, pending.id, pending.version, [privileged])

    assert {:error, :stale} =
             Roles.assign(actor, pending.id, pending.version, [%{privileged | id: 999_999}])

    assert {:ok, %{rows: []}} = Audit.list(c.owner, 1, "role.updated")
  end

  test "only material changes advance versions and appear in the audit history", c do
    attrs = role("Team", ["users.view", "users.invite"])
    {:ok, role} = Roles.create(c.owner, attrs)
    Changes.subscribe(:sessions)
    assert {:ok, ^role} = Roles.update(c.owner, role.id, role.version, attrs)
    assert {:ok, :assigned} = Roles.assign(c.owner, c.member.id, c.member.version, [])
    refute_received :recheck_session
    assert {:ok, %{rows: []}} = Audit.list(c.owner, 1, "user.roles")
    assert {:ok, :assigned} = Roles.assign(c.owner, c.member.id, c.member.version, [role])
    assert_received :recheck_session

    assert {:ok, edited} = Roles.update(c.owner, role.id, role.version, %{"name" => "Empfang"})
    assert edited.version == role.version + 1
    assert {:ok, %{rows: [event]}} = Audit.list(c.owner, 1, "role.updated")

    assert event.details == %{
             "fields" => ["name"],
             "added" => [],
             "removed" => [],
             "version" => edited.version
           }
  end

  test "deactivation closes sessions and retires all pending recovery links", c do
    assert {:error, :forbidden} =
             Accounts.set_enabled(c.owner, c.owner.id, c.owner.version, false)

    {:ok, %{code: code}} = Accounts.issue_recovery(c.owner, c.member.id, c.member.version)
    user = Accounts.current_user(c.token)
    assert {:ok, :updated} = Accounts.set_enabled(c.owner, user.id, user.version, false)
    refute Accounts.current_user(c.token)
    assert {:error, :invalid_credentials} = Accounts.log_in(@email, @password)
    assert {:ok, [%{status: :disabled} = disabled]} = Accounts.list_users(c.owner)
    assert {:error, :inactive} = Accounts.issue_recovery(c.owner, user.id, disabled.version)
    assert {:ok, :updated} = Accounts.set_enabled(c.owner, user.id, disabled.version, true)
    assert {:error, :invalid_code} = Accounts.set_password(:recover, attrs(@email, code))
    assert {:ok, _} = Accounts.log_in(@email, @password)
  end

  test "a recovery link is single-use, scoped and invalidates prior sessions", c do
    {:ok, %{code: code}} = Accounts.issue_recovery(c.owner, c.member.id, c.member.version)
    assert {:error, :invalid_code} = Accounts.set_password(:reset, attrs(@email, code))

    assert {:error, :invalid_code} =
             Accounts.set_password(:recover, attrs("other@example.org", code))

    assert {:ok, _} = Accounts.set_password(:recover, attrs(@email, code, "my changed secret"))
    refute Accounts.current_user(c.token)
    assert {:error, :invalid_code} = Accounts.set_password(:recover, attrs(@email, code))
    assert {:ok, _} = Accounts.log_in(@email, "my changed secret")

    for action <- ["recovery.issued", "account.recover"] do
      assert {:ok, %{rows: [event]}} = Audit.list(c.owner, 1, action)
      assert event.details == %{}
    end
  end

  defp role(name, keys), do: %{"name" => name, "permissions" => keys}

  defp attrs(email, code, password \\ @password) do
    %{
      "email" => email,
      "code" => code,
      "password" => password,
      "password_confirmation" => password
    }
  end
end
