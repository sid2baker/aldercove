defmodule Workspace.CryptoTest do
  use Workspace.DataCase, async: true
  alias Workspace.{Accounts, Accounts.User, Audit, Branding, Crypto, Roles}

  test "the startup key check requires an authentic database marker" do
    assert :ok = Repo.verify_key!()
    Repo.query!("UPDATE data_key_check SET marker = randomblob(31)")
    assert_raise RuntimeError, ~r/failed authentication/, &Repo.verify_key!/0
  end

  test "each encryption uses a fresh nonce and authenticates its context and contents" do
    value = "user@example.org"
    first = Crypto.encrypt("users.email", value)
    second = Crypto.encrypt("users.email", value)
    refute first == second
    assert Crypto.decrypt!("users.email", first) == value
    assert Crypto.decrypt!("users.email", second) == value

    <<prefix::binary-size(29), byte, tail::binary>> = first
    changed = <<prefix::binary, Bitwise.bxor(byte, 1), tail::binary>>

    for {field, data} <- [{"roles.name", first}, {"users.email", changed}, {"users.email", value}] do
      assert_raise RuntimeError, ~r/failed authentication/, fn -> Crypto.decrypt!(field, data) end
    end
  end

  test "stored credentials, free text, grants and audit details require authenticated decryption" do
    {:ok, code} = Accounts.issue_admin_code(:setup)
    email = "fixture@example.org"
    password = "a local test password"

    {:ok, id} =
      Accounts.set_password(:setup, %{
        "email" => email,
        "password" => password,
        "password_confirmation" => password,
        "code" => code
      })

    owner = Repo.get!(User, id)

    {:ok, role} =
      Roles.create(owner, %{
        "name" => "Empfang",
        "description" => "Terminplanung",
        "permissions" => ["users.view"]
      })

    {:ok, _} = Branding.update(owner, Branding.current().version, "Beispielteam")

    [[address, index, hash]] =
      Repo.query!("SELECT email, email_lookup, password_hash FROM users WHERE id = ?", [id]).rows

    assert Crypto.decrypt!("users.email", address) == email
    assert index == User.email_lookup(" FIXTURE@example.org ")
    refute index == email
    refute index == Crypto.lookup("roles.name", email)
    assert String.starts_with?(Crypto.decrypt!("users.password_hash", hash), "$argon2id$")

    [[name, key, description, grants]] =
      Repo.query!("SELECT name, name_key, description, permissions FROM roles WHERE id = ?", [
        role.id
      ]).rows

    assert Crypto.decrypt!("roles.name", name) == "Empfang"
    refute key == "empfang"
    assert Crypto.decrypt!("roles.description", description) == "Terminplanung"
    assert Jason.decode!(Crypto.decrypt!("roles.permissions", grants)) == ["users.view"]

    [[details]] =
      Repo.query!("SELECT details FROM audit_events WHERE action = 'role.created'").rows

    {:ok, %{rows: [event]}} = Audit.list(owner, 1, "role.created")
    assert Jason.decode!(Crypto.decrypt!("audit_events.details", details)) == event.details
    [[brand]] = Repo.query!("SELECT name FROM branding").rows
    assert Crypto.decrypt!("branding.name", brand) == "Beispielteam"
  end
end
