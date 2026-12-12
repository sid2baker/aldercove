defmodule WorkspaceWeb.ProfileTest do
  use WorkspaceWeb.ConnCase

  alias Workspace.{
    Accounts,
    Accounts.Avatar,
    Accounts.Session,
    Audit,
    Branding,
    Icon,
    Repo,
    Roles
  }

  @email "member@example.org"
  @password "a local test passphrase"
  @new_password "a different test passphrase"

  setup do
    {:ok, setup} = Accounts.issue_admin_code(:setup)
    {:ok, _} = Accounts.set_password(:setup, attrs("admin@example.org", setup))
    {:ok, {admin, admin_token}} = Accounts.log_in("admin@example.org", @password)
    {:ok, %{code: code}} = Accounts.invite(admin, @email)
    {:ok, _} = Accounts.set_password(:register, attrs(@email, code))
    {:ok, {member, token}} = Accounts.log_in(@email, @password)

    %{
      admin: admin,
      admin_token: admin_token,
      member: member,
      token: token,
      signed_in: init_test_session(build_conn(), token: token)
    }
  end

  test "changing the login address rotates the session without extending it", c do
    expiry = DateTime.add(DateTime.utc_now(:second), 600)

    Repo.get!(Session, Accounts.session_hash(c.token))
    |> Ecto.Changeset.change(expires_at: expiry)
    |> Repo.update!()

    {:ok, {_, other}} = Accounts.log_in(@email, @password)
    {:ok, tab, _} = live(init_test_session(build_conn(), token: other), ~p"/account")
    {:ok, %{code: link}} = Accounts.issue_recovery(c.admin, c.member.id, c.member.version)

    {conn, log} =
      ExUnit.CaptureLog.with_log(fn ->
        post(c.signed_in, ~p"/account/email", %{
          "email" => " New@Example.org ",
          "current_password" => @password,
          "id" => c.admin.id
        })
      end)

    assert redirected_to(conn) == "/account"
    assert_redirect(tab, "/login")
    assert is_nil(Accounts.current_user(other))
    assert is_nil(Accounts.current_user(c.token))
    replacement = get_session(conn, :token)

    assert Repo.get!(Session, Accounts.session_hash(replacement)).expires_at == expiry

    assert Accounts.current_user(replacement).email == "new@example.org"
    assert Accounts.current_user(c.admin_token).email == c.admin.email
    assert {:error, :invalid_credentials} = Accounts.log_in(@email, @password)
    assert {:ok, _} = Accounts.log_in("new@example.org", @password)

    assert {:error, :invalid_code} =
             Accounts.set_password(:recover, attrs("new@example.org", link))

    assert {:ok, %{rows: [event]}} = Audit.list(c.admin, 1, "account.email_changed")
    assert event.details == %{}
    refute log =~ "example.org"
    refute log =~ @password
  end

  test "failed changes leave both sessions and credentials intact", c do
    {:ok, {_, other}} = Accounts.log_in(@email, @password)
    assert redirected_to(post(c.conn, ~p"/account/email", %{})) == "/login"
    assert redirected_to(post(c.conn, ~p"/account/password", %{})) == "/login"

    for {email, reason} <- [
          {"broken", :invalid_email},
          {"ADMIN@example.org", :already_exists},
          {@email, :unchanged}
        ] do
      assert {:error, ^reason} =
               Accounts.change_credentials(c.member, c.token, :email, %{
                 "email" => email,
                 "current_password" => @password
               })
    end

    for {params, reason} <- [
          {%{"current_password" => "wrong"}, :invalid_credentials},
          {%{"current_password" => @password, "password" => "short"}, :invalid_password},
          {%{"current_password" => @password, "password" => @new_password}, :mismatch}
        ] do
      assert {:error, ^reason} = Accounts.change_credentials(c.member, c.token, :password, params)
    end

    assert Accounts.current_user(c.token).email == @email
    assert Accounts.current_user(other).email == @email
    assert {:ok, %{rows: []}} = Audit.list(c.admin, 1, "account.email_changed")
  end

  test "only an active session of the caller can change its password", c do
    params = %{
      "password" => @new_password,
      "password_confirmation" => @new_password,
      "current_password" => @password
    }

    assert {:error, :forbidden} =
             Accounts.change_credentials(c.member, c.admin_token, :password, params)

    {:ok, {_, other}} = Accounts.log_in(@email, @password)
    conn = post(c.signed_in, ~p"/account/password", params)
    assert redirected_to(conn) == "/account"
    assert Accounts.current_user(get_session(conn, :token)).id == c.member.id
    refute Accounts.current_user(c.token)
    refute Accounts.current_user(other)
    assert {:error, :invalid_credentials} = Accounts.log_in(@email, @password)
    assert {:ok, _} = Accounts.log_in(@email, @new_password)
    assert {:ok, %{rows: [event]}} = Audit.list(c.admin, 1, "account.password_changed")
    assert event.details == %{}
  end

  test "a profile image is private, replaceable and independent of the public logo", c do
    assert {:error, :invalid_image} = Avatar.update(c.member, "incomplete")
    assert {:ok, _} = Avatar.update(c.member, pixels())
    assert redirected_to(get(c.conn, ~p"/account/avatar.png")) == "/login"
    assert {:error, :not_found} = Avatar.get(c.admin)
    assert is_nil(Branding.logo())
    image = get(c.signed_in, ~p"/account/avatar.png")
    assert get_resp_header(image, "content-type") == ["image/png"]
    assert get_resp_header(image, "cache-control") == ["no-store"]
    assert_png(response(image, 200))
    assert {:error, :stale} = Avatar.update(c.member, :remove)
    assert {:ok, _} = Avatar.update(image.assigns.current_user, :remove)
    assert response(get(c.signed_in, ~p"/account/avatar.png"), 404) == ""
  end

  test "only administrators can update the public name and shared logo and favicon", c do
    assert %{name: "Workspace", version: version, has_logo: false} = Branding.current()
    assert redirected_to(get(c.conn, ~p"/favicon.ico")) == "/images/workspace.png"
    assert {:error, :forbidden} = Branding.update(c.member, version, "Studio")
    assert {:error, :invalid_image} = Branding.update(c.admin, version, "Name", <<1, 2>>)

    for name <- ["  ", "Studio\0Name", String.duplicate("x", 81)] do
      assert {:error, :invalid_name} = Branding.update(c.admin, version, name)
    end

    assert {:ok, changed} = Branding.update(c.admin, version, " Studio am See ", pixels())
    assert %{name: "Studio am See", has_logo: true, version: ^changed} = Branding.current()
    assert {:error, :stale} = Branding.update(c.admin, version, "Old")
    logo = response(get(c.conn, ~p"/branding/logo.png"), 200)
    assert_png(logo)
    assert logo == response(get(c.conn, ~p"/favicon.ico"), 200)
    assert {:ok, next} = Branding.update(c.admin, changed, "Studio am Meer")
    assert Branding.logo() == logo
    assert {:ok, removed} = Branding.update(c.admin, next, "Studio am Meer", :remove)
    assert is_nil(Branding.logo())
    assert {:ok, %{rows: [last, second, first]}} = Audit.list(c.admin, 1, "branding.updated")
    assert last.details == %{"fields" => ["logo"], "version" => removed}
    assert second.details == %{"fields" => ["name"], "version" => next}

    assert Map.update!(first.details, "fields", &Enum.sort/1) ==
             %{"fields" => ["logo", "name"], "version" => changed}
  end

  test "a previously loaded admin cannot change the brand after demotion", c do
    {:ok, _} = Roles.assign(c.admin, c.member.id, c.member.version, [], :admin)
    admin = Accounts.current_user(get_session(c.signed_in, :token))
    version = Branding.current().version
    {:ok, _} = Roles.assign(c.admin, admin.id, admin.version, [], :member)
    assert {:error, :forbidden} = Branding.update(admin, version, "Studio")
  end

  defp pixels, do: :binary.copy(<<42, 127, 235, 255>>, Icon.size() * Icon.size())

  defp assert_png(png) do
    assert <<137, "PNG\r\n", 26, "\n", 13::32, "IHDR", 256::32, 256::32, 8, 6, 0, 0, 0, _::32,
             length::32, "IDAT", data::binary-size(length), _::32, 0::32, "IEND", _::32>> = png

    row = :binary.copy(<<42, 127, 235, 255>>, 256)
    assert :zlib.uncompress(data) == :binary.copy(<<0, row::binary>>, 256)
  end

  defp attrs(email, code),
    do: %{
      "email" => email,
      "code" => code,
      "password" => @password,
      "password_confirmation" => @password
    }
end
