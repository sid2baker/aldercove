defmodule WorkspaceWeb.AccountFlowTest do
  use WorkspaceWeb.ConnCase
  alias Workspace.Accounts

  @email "team@example.org"
  @password "a local test password"

  test "the CLI prints a setup link that survives a validation error", %{conn: conn} do
    output = ExUnit.CaptureIO.capture_io(fn -> Workspace.Admin.main(["setup"]) end)
    link = output |> String.split() |> List.last() |> URI.new!()
    origin = Application.fetch_env!(:workspace, :public_url)
    assert %{link | fragment: nil} == URI.merge(origin, "/setup")
    assert link.fragment =~ ~r/^[A-Za-z0-9_-]{43}$/

    html = html_response(get(conn, link.path), 200)
    assert html =~ "bin/admin setup"
    refute html =~ link.fragment

    params = attrs(@email, link.fragment)
    invalid = Map.put(params, "password_confirmation", "different")
    retry = html_response(post(conn, link.path, invalid), 422)
    assert retry =~ ~s(value="#{link.fragment}")
    refute retry =~ "bin/admin setup"
    refute retry =~ @password
    assert redirected_to(post(conn, link.path, params)) == "/login"
    assert redirected_to(post(build_conn(), link.path, params), 303) == "/login"
  end

  test "setup, invitation, registration and sign-out in two independent browsers", %{conn: conn} do
    assert redirected_to(get(conn, ~p"/")) == "/setup"
    assert html_response(get(conn, ~p"/setup"), 200) =~ "Admin-Konto einrichten"
    {:ok, code} = Accounts.issue_admin_code(:setup)
    setup = post(conn, ~p"/setup", attrs("admin@example.org", code))
    assert redirected_to(setup) == "/login"
    assert redirected_to(get(conn, ~p"/setup")) == "/login"

    admin = post(conn, ~p"/login", %{"email" => "admin@example.org", "password" => @password})
    assert redirected_to(admin) == "/"
    assert redirected_to(get(admin, ~p"/")) == "/admin/users"
    assert html_response(get(admin, ~p"/admin/users"), 200) =~ ~p"/admin/branding"
    assert html_response(get(admin, ~p"/admin/branding"), 200) =~ "Anzeigename"

    page = get(admin, ~p"/admin/users")
    assert get_resp_header(page, "cache-control") == ["no-store"]
    {:ok, view, _} = live(page)

    invalid = view |> form("#invite-form", email: "invalid") |> render_submit()
    assert invalid =~ "gültige E-Mail-Adresse"

    html = view |> form("#invite-form", email: @email) |> render_submit()
    assert html =~ ~s(aria-label="Einladungslink kopieren")
    assert html =~ ~s(aria-controls="invitation")
    [_, invite] = Regex.run(~r"/register#([A-Za-z0-9_-]+)", html)
    refute html_response(get(admin, ~p"/admin/users"), 200) =~ invite

    retry = html_response(post(conn, ~p"/register", attrs("wrong@example.org", invite)), 422)
    assert retry =~ ~s(value="#{invite}")
    assert retry =~ ~s(value="wrong@example.org")
    refute retry =~ @password
    registration = post(conn, ~p"/register", Map.put(attrs(@email, invite), "role", "admin"))
    assert redirected_to(registration) == "/login"
    member = post(conn, ~p"/login", %{"email" => @email, "password" => @password})
    assert redirected_to(get(member, ~p"/")) == "/account"
    home = html_response(get(member, ~p"/account"), 200)
    assert home =~ @email
    refute home =~ "/admin/"
    assert response(get(member, ~p"/admin/branding"), 403)
    assert response(get(member, ~p"/admin/users"), 403)
    token = get_session(member, :token)
    assert redirected_to(post(member, ~p"/logout")) == "/login"
    refute Accounts.current_user(token)
  end

  test "a browser route without a permission denies even the admin", %{conn: conn} do
    {:ok, code} = Accounts.issue_admin_code(:setup)
    {:ok, id} = Accounts.set_password(:setup, attrs(@email, code))
    {:ok, {_, token}} = Accounts.log_in(@email, @password)

    {denied, log} =
      ExUnit.CaptureLog.with_log([metadata: [:event, :actor_id]], fn ->
        conn
        |> init_test_session(token: token)
        |> WorkspaceWeb.Authorization.call([])
      end)

    assert denied.halted
    assert response(denied, 403)
    assert log =~ "access.denied"
    assert log =~ "actor_id=#{id}"
  end

  test "the user list counts expired invitations separately and refreshes after revocation", %{
    conn: conn
  } do
    {:ok, setup} = Accounts.issue_admin_code(:setup)
    {:ok, _} = Accounts.set_password(:setup, attrs("admin@example.org", setup))
    {:ok, {admin, token}} = Accounts.log_in("admin@example.org", @password)
    conn = init_test_session(conn, token: token)

    {:ok, _} = Accounts.invite(admin, "expired@example.org")
    {:ok, [expired]} = Accounts.list_users(admin)

    Workspace.Repo.get!(Accounts.User, expired.id)
    |> Ecto.Changeset.change(code_expires_at: DateTime.utc_now(:second))
    |> Workspace.Repo.update!()

    {:ok, _} = Accounts.invite(admin, @email)

    html = html_response(get(conn, ~p"/admin/users"), 200)
    assert html =~ ~r/Alle\s*<span>2<\/span>/
    assert html =~ ~r/Eingeladen\s*<span>1<\/span>/
    assert html =~ ~r/Abgelaufen\s*<span>1<\/span>/

    {:ok, view, _} = live(conn, ~p"/admin/users")
    html = view |> form("#revoke-#{expired.id}") |> render_submit()
    assert html =~ "Einladung zurückgezogen."
    assert html =~ ~r/Alle\s*<span>1<\/span>/
    assert html =~ ~r/Abgelaufen\s*<span>0<\/span>/
    refute html =~ ~s(data-status="expired")
  end

  test "registration and login cannot bypass initial setup", %{conn: conn} do
    assert html_response(post(conn, ~p"/register", attrs(@email, "")), 422) =~ "ungültig"
    assert html_response(post(conn, ~p"/login", attrs(@email, "")), 422) =~ "stimmt nicht"
    assert Accounts.setup_required?()
  end

  test "request and account logs correlate without including form values", %{conn: conn} do
    {:ok, code} = Accounts.issue_admin_code(:setup)

    {response, log} =
      ExUnit.CaptureLog.with_log([metadata: [:request_id, :event, :route, :status]], fn ->
        post(conn, ~p"/setup", attrs(@email, code))
      end)

    [request_id] = get_resp_header(response, "x-request-id")
    assert log =~ request_id
    assert log =~ "account.setup"
    assert log =~ "http.request"
    assert log =~ "/setup"
    assert log =~ "302"
    refute log =~ @email
    refute log =~ @password
    refute log =~ code
  end

  defp attrs(email, code) do
    %{
      "email" => email,
      "password" => @password,
      "password_confirmation" => @password,
      "code" => code
    }
  end
end
