defmodule Workspace.AccountsTest do
  use Workspace.DataCase
  alias Workspace.Accounts
  alias Workspace.Accounts.{Session, User}

  @admin "admin@example.org"
  @email "team@example.org"
  @password "this is a test passphrase"

  test "only the latest setup code can initialize the single admin" do
    assert Accounts.setup_required?()
    assert {:error, :wrong_state} = Accounts.issue_admin_code(:reset)
    {:ok, first} = Accounts.issue_admin_code(:setup)
    {:ok, code} = Accounts.issue_admin_code(:setup)
    assert {:error, :invalid_code} = Accounts.set_password(:setup, attrs(first))
    assert {:error, :invalid_code} = Accounts.set_password(:register, attrs(code))
    assert {:ok, _} = Accounts.set_password(:setup, attrs(code))
    refute Accounts.setup_required?()
    assert {:error, :wrong_state} = Accounts.issue_admin_code(:setup)
    assert {:error, :invalid_code} = Accounts.set_password(:setup, attrs(code))
  end

  test "invitations bind a normalized address, expire, and cannot replace active accounts" do
    admin = admin()
    assert {:error, :invalid_email} = Accounts.invite(admin, "broken")
    assert {:error, :already_exists} = Accounts.invite(admin, @admin)
    {:ok, %{code: code}} = Accounts.invite(admin, " TEAM@Example.org ")
    {:ok, [invited]} = Accounts.list_users(admin)
    assert invited.email == @email
    assert {:error, :invalid_code} = Accounts.set_password(:register, attrs(code))
    assert {:error, :invalid_code} = Accounts.set_password(:reset, attrs(code))

    Repo.update!(change(Repo.get!(User, invited.id), code_expires_at: DateTime.utc_now(:second)))
    assert {:error, :invalid_code} = Accounts.set_password(:register, attrs(code, @email))
    {:ok, %{code: code}} = Accounts.renew_invitation(admin, invited.id, invited.version)

    assert {:error, :invalid_password} =
             Accounts.set_password(:register, attrs(code, @email, "short"))

    assert {:ok, _} = Accounts.set_password(:register, attrs(code, @email))
    assert {:error, :invalid_code} = Accounts.set_password(:register, attrs(code, @email))
    assert {:error, :already_exists} = Accounts.invite(admin, @email)
    assert {:error, :stale} = Accounts.revoke_invitation(admin, invited.id, invited.version)
    assert {:ok, {%User{kind: :member}, _}} = Accounts.log_in(@email, @password)
  end

  test "renewal and revocation immediately retire previously issued codes" do
    admin = admin()
    {:ok, %{code: first}} = Accounts.invite(admin, @email)
    assert {:error, :already_exists} = Accounts.invite(admin, @email)
    {:ok, [original]} = Accounts.list_users(admin)
    {:ok, %{code: second}} = Accounts.renew_invitation(admin, original.id, original.version)
    assert {:error, :stale} = Accounts.renew_invitation(admin, original.id, original.version)
    assert {:error, :stale} = Accounts.revoke_invitation(admin, original.id, original.version)
    assert {:error, :invalid_code} = Accounts.set_password(:register, attrs(first, @email))
    {:ok, [user]} = Accounts.list_users(admin)
    assert {:ok, :revoked} = Accounts.revoke_invitation(admin, user.id, user.version)
    assert {:error, :not_found} = Accounts.renew_invitation(admin, user.id, user.version)
    assert {:ok, []} = Accounts.list_users(admin)
    assert {:error, :invalid_code} = Accounts.set_password(:register, attrs(second, @email))
  end

  test "user management requires permission even when called outside HTTP" do
    admin = admin()
    {:ok, %{code: code}} = Accounts.invite(admin, @email)
    {:ok, id} = Accounts.set_password(:register, attrs(code, @email))
    member = Repo.get!(User, id)
    {:ok, %{code: pending_code}} = Accounts.invite(admin, "new@example.org")
    pending = Repo.get_by!(User, email_lookup: User.email_lookup("new@example.org"))

    assert {:error, :forbidden} = Accounts.list_users(member)
    assert {:error, :forbidden} = Accounts.invite(member, pending.email)
    assert {:error, :forbidden} = Accounts.revoke_invitation(member, pending.id, pending.version)
    assert {:ok, _} = Accounts.set_password(:register, attrs(pending_code, pending.email))
  end

  test "admin reset only replaces the password and terminates all previous sessions" do
    admin = admin()
    {:ok, {_, first}} = Accounts.log_in(@admin, @password)
    {:ok, {_, second}} = Accounts.log_in(@admin, @password)
    {:ok, code} = Accounts.issue_admin_code(:reset)
    assert Accounts.current_user(first).id == admin.id
    new_password = "a different passphrase"
    params = attrs(code, @email, new_password)

    assert {:error, :mismatch} =
             Accounts.set_password(:reset, %{params | "password_confirmation" => "different"})

    assert {:ok, _} = Accounts.set_password(:reset, params)
    refute Accounts.current_user(first)
    refute Accounts.current_user(second)
    assert {:error, :invalid_code} = Accounts.set_password(:reset, params)
    assert {:error, :invalid_credentials} = Accounts.log_in(@admin, @password)
    assert {:ok, {_, _}} = Accounts.log_in(@admin, new_password)
  end

  test "expired sessions no longer identify a user" do
    admin()
    {:ok, {_, token}} = Accounts.log_in(@admin, @password)
    Repo.update_all(Session, set: [expires_at: DateTime.utc_now(:second)])
    refute Accounts.current_user(token)
  end

  test "activity refreshes the idle window without extending the absolute expiry" do
    admin = admin()
    {:ok, {_, token}} = Accounts.log_in(@admin, @password)
    original = Repo.one!(Session)
    now = DateTime.utc_now(:second)
    Repo.update_all(Session, set: [last_seen_at: DateTime.add(now, -120)])
    assert Accounts.current_user(token).id == admin.id
    refreshed = Repo.one!(Session)
    assert DateTime.compare(refreshed.last_seen_at, now) in [:eq, :gt]
    assert refreshed.expires_at == original.expires_at

    Repo.update_all(Session, set: [last_seen_at: DateTime.add(now, -Session.idle_seconds())])
    refute Accounts.current_user(token)
  end

  defp admin do
    {:ok, code} = Accounts.issue_admin_code(:setup)
    {:ok, id} = Accounts.set_password(:setup, attrs(code))
    Repo.get!(User, id)
  end

  defp attrs(code, email \\ @admin, password \\ @password) do
    %{
      "code" => code,
      "email" => email,
      "password" => password,
      "password_confirmation" => password
    }
  end
end
