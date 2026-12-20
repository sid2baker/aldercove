defmodule Aldercove.AccessTest do
  use ExUnit.Case
  import Ash.Signals.Test
  alias Aldercove.{Account, Identity, Event, Role, Brand, Secrets, Repo, Session}
  @password "a sufficiently long secret"
  @owner "owner@example.org"
  @email "test@example.org"

  test "password hashes from the original Argon2id helper still verify" do
    stored =
      Base.decode16!(
        "000102030405060708090a0b0c0d0e0f2eb75657d8983e71fef368809ecf769684eef45607c9d49d8594010182d79b52",
        case: :lower
      )

    Repo.query!("UPDATE accounts SET password_hash = ?", [stored])
    assert {:ok, _} = Identity.sign_in(@owner, "legacy password test")
    assert {:error, :invalid} = Identity.sign_in(@owner, "wrong password")
  end

  test "password sign-in preserves whitespace and only runs through AshAuthentication", %{
    token: token
  } do
    password = "  with spaces at both ends  "
    assert {:ok, _} = Identity.change_credentials(token, @password, @owner, password)
    assert {:ok, _} = Identity.sign_in(@owner, password)
    assert {:error, :invalid} = Identity.sign_in(@owner, String.trim(password))
    assert {:error, :invalid} = Identity.sign_in(@email, password)
    refute Ash.Resource.Info.action(Account, :register_with_password)

    input = %{login: Secrets.lookup(@owner), password: password}
    query = Ash.Query.for_read(Account, :sign_in_with_password, input)
    assert {:error, %Ash.Error.Forbidden{}} = Ash.read_one(query, authorize?: true)
  end

  defp run(resource, action, args, actor) do
    resource |> Ash.ActionInput.for_action(action, args, actor: actor) |> Ash.run_action()
  end

  setup do
    for table <- ~w(sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    {:ok, old} = Identity.setup()
    {:ok, code} = Identity.setup()
    assert {:error, _} = Identity.redeem(old, @owner, @password)
    assert {:ok, _} = Identity.redeem(code, @owner, @password)
    assert {:error, :closed} = Identity.setup()
    {:ok, token} = Identity.sign_in(@owner, @password)
    {:ok, token: token}
  end

  test "access signals audit the correct subject and actor exactly once", %{token: admin} do
    {:ok, %{id: owner}} = Identity.current(admin)

    assert {:ok, _} =
             assert_emits_signal(
               Aldercove.Access.Signals,
               :account_changed,
               %{actor_id: ^owner, operation: :invite},
               fn ->
                 run(Account, :invite_member, %{email: @email}, admin)
               end
             )

    member = Enum.find(Ash.read!(Account, actor: admin), &(&1.state == :pending))

    assert [%{actor_id: ^owner, subject_id: target}] =
             Enum.filter(Ash.read!(Event, actor: admin), &(&1.operation == :invite))

    assert target == member.id

    assert {:error, _} =
             Ash.create(Event, %{subject_id: target, operation: :disable},
               action: :record,
               actor: admin
             )
  end

  test "Activity resolves labels only for resources the viewer can read", %{token: admin} do
    {:ok, code} = run(Account, :invite_member, %{email: @email}, admin)
    {:ok, _} = Identity.redeem(code, @email, @password)
    {:ok, viewer} = Identity.sign_in(@email, @password)
    {:ok, %{id: id}} = Identity.current(viewer)

    {:ok, role} =
      run(Role, :define_role, %{name: "Review team", permissions: ["audit.view"]}, admin)

    {:ok, _} = run(Account, :assign_roles, %{id: id, kind: :member, role_ids: [role]}, admin)
    {:ok, _} = Aldercove.Scanning.receive_file("private.txt", "contents", admin)
    {:ok, _} = run(Brand, :set_brand, %{name: "North", version: 0}, admin)

    labels = fn actor ->
      Event
      |> Ash.Query.for_read(:browse, %{}, actor: actor)
      |> Ash.read!(page: [limit: 20])
      |> Map.fetch!(:results)
      |> Map.new(&{&1.operation, &1.labels})
    end

    full = labels.(admin)
    assert %{actor: @owner, subject: @email} = full.invite
    assert full.define_role.subject == "Review team"
    assert full.document_received.subject == "private.txt"
    assert full.rename.subject == "North"

    restricted = labels.(viewer)
    assert %{actor: nil, subject: nil, kind: :account} = restricted.invite
    assert %{actor: nil, subject: nil, kind: :role} = restricted.define_role
    assert %{actor: nil, subject: nil, kind: :document} = restricted.document_received
    assert restricted.rename.subject == "North"
  end

  test "invitation, recovery, disable and reactivation", %{token: admin} do
    assert {:error, _} = Ash.create(Account, %{}, action: :setup)
    assert {:ok, code} = run(Account, :invite_member, %{email: @email}, admin)
    assert {:error, _} = run(Account, :invite_member, %{email: @email}, admin)

    assert Enum.all?(
             Ash.read!(Account, actor: admin),
             &match?(%Ash.ForbiddenField{}, &1.password_hash)
           )

    assert {:error, _} = Identity.redeem(code, @owner, @password)
    assert {:ok, _} = Identity.redeem(code, @email, @password)
    assert {:error, _} = Identity.redeem(code, @email, @password)
    {:ok, user} = Identity.sign_in(@email, @password)
    assert {:error, _} = Ash.read(Account, actor: user)
    {:ok, %{id: id}} = Identity.current(user)
    assert {:ok, recovery} = run(Account, :recover, %{id: id}, admin)
    assert {:ok, _} = run(Account, :suspend, %{id: id}, admin)
    assert {:error, _} = Identity.current(user)
    assert {:error, :invalid} = Identity.sign_in(@email, @password)
    assert {:ok, _} = run(Account, :reactivate, %{id: id}, admin)
    assert {:error, _} = Identity.redeem(recovery, @email, @password)
    assert {:error, _} = Identity.current(user)
    assert {:ok, _} = Identity.sign_in(@email, @password)
    assert Enum.any?(Ash.read!(Event, actor: admin), &(&1.operation == :disable))
  end

  test "a delegated administrator cannot escalate or keep revoked grants", %{token: admin} do
    {:ok, code} = run(Account, :invite_member, %{email: @email}, admin)
    {:ok, _} = Identity.redeem(code, @email, @password)
    {:ok, user} = Identity.sign_in(@email, @password)
    {:ok, %{id: id}} = Identity.current(user)
    {:ok, %{id: owner}} = Identity.current(admin)
    assert {:error, _} = run(Account, :suspend, %{id: owner}, admin)

    assert {:error, _} =
             run(Role, :define_role, %{name: "bad", permissions: ["users.invite"]}, admin)

    {:ok, role} =
      run(
        Role,
        :define_role,
        %{
          name: "team",
          permissions: ~w(users.view users.invite roles.view roles.assign roles.manage)
        },
        admin
      )

    assign = %{id: id, kind: :member, role_ids: [role]}
    assert {:ok, ^id} = run(Account, :assign_roles, assign, admin)
    assert {:ok, _} = run(Account, :invite_member, %{email: "next@example.org"}, user)

    assert {:error, _} =
             run(Role, :define_role, %{name: "more", permissions: ["audit.view"]}, user)

    assert {:error, _} = run(Account, :assign_roles, %{assign | kind: :admin}, user)
    assert {:error, _} = run(Account, :assign_roles, %{assign | id: owner}, user)

    pending =
      Ash.ActionInput.for_action(Account, :invite_member, %{email: "pending@example.org"},
        actor: user
      )

    assert Ash.can?(pending, user)
    assert {:ok, _} = run(Account, :assign_roles, %{assign | role_ids: []}, admin)
    # Exercise the in-transaction check even when the initial authorization was skipped.
    assert {:error, _} = Ash.run_action(pending, authorize?: false)
    assert {:error, _} = run(Account, :invite_member, %{email: "later@example.org"}, user)
  end

  test "brand changes are encrypted, versioned and roll back on audit failure", %{token: admin} do
    assert {:ok, _} = run(Brand, :set_brand, %{name: "Nord", version: 0}, admin)
    assert {:error, _} = run(Brand, :set_brand, %{name: "West", version: 0}, admin)
    assert {:ok, _} = run(Brand, :set_brand, %{name: "Ost", version: 1}, admin)

    Repo.query!(
      "CREATE TRIGGER reject_event BEFORE INSERT ON events BEGIN SELECT RAISE(ABORT, 'audit failed'); END"
    )

    try do
      assert {:error, _} = run(Brand, :set_brand, %{name: "Süd", version: 2}, admin)
    after
      Repo.query!("DROP TRIGGER reject_event")
    end

    assert %{version: 2, name: sealed} = Ash.read_one!(Brand)
    refute sealed == "Ost"
    assert Secrets.open(sealed, "brand") == "Ost"
  end

  test "session checks are read-only and sign out invalidates the token", %{token: admin} do
    session = Ash.read_one!(Session, authorize?: false)
    assert session.digest == Secrets.digest(admin)
    assert {:ok, _} = Identity.current(admin)
    assert {:ok, _} = Identity.current(session)
    assert Ash.read_one!(Session, authorize?: false) == session
    assert :ok = Identity.sign_out(admin)
    assert {:error, :unauthorized} = Identity.current(admin)
    assert {:error, :unauthorized} = Identity.current(session)
    assert [] == Ash.read!(Session, authorize?: false)
  end

  test "credential rotation revokes previous sessions and recovery codes", %{token: token} do
    {:ok, other} = Identity.sign_in(@owner, @password)
    {:ok, reset} = Identity.reset_owner()
    assert {:error, _} = Identity.change_credentials(token, "wrong", @email, "")

    {:ok, replacement} =
      Identity.change_credentials(token, @password, @email, "a different password")

    assert {:error, _} = Identity.current(token)
    assert {:error, _} = Identity.current(other)
    assert {:error, _} = Identity.redeem(reset, @owner, @password)
    assert {:ok, _} = Identity.current(replacement)
    assert Ash.read_one!(Session, authorize?: false).digest == Secrets.digest(replacement)
    assert {:ok, _} = Identity.sign_in(@email, "a different password")
  end

  test "renewal, cancellation, expiry and simultaneous code exchange", %{token: admin} do
    {:ok, old} = run(Account, :invite_member, %{email: @email}, admin)
    pending = Enum.find(Ash.read!(Account, actor: admin), &(&1.state == :pending))
    {:ok, new} = run(Account, :renew, %{id: pending.id}, admin)
    assert {:error, _} = Identity.redeem(old, @email, @password)
    assert {:ok, _} = run(Account, :revoke_invitation, %{id: pending.id}, admin)
    assert {:error, _} = Identity.redeem(new, @email, @password)
    {:ok, code} = run(Account, :invite_member, %{email: @email}, admin)

    results =
      1..2
      |> Task.async_stream(fn _ -> Identity.redeem(code, @email, @password) end)
      |> Enum.to_list()

    assert Enum.count(results, &match?({:ok, {:ok, _}}, &1)) == 1
    {:ok, reset} = Identity.reset_owner()
    Repo.query!("UPDATE accounts SET deadline = 0")
    assert {:error, _} = Identity.redeem(reset, @owner, @password)
  end
end
