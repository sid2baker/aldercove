defmodule Aldercove.WebTest do
  use ExUnit.Case
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  @endpoint Aldercove.Web.Endpoint
  alias Aldercove.{Repo, Identity}

  test "page assets are versioned by their content" do
    html = get(build_conn(), "/") |> html_response(200)

    for file <- ~w(app.js app.css) do
      body = get(build_conn(), "/" <> file) |> response(200)
      digest = :crypto.hash(:sha256, body) |> Base.url_encode64(padding: false)
      assert html =~ "/#{file}?vsn=#{digest}"
    end
  end

  test "unknown routes return a quiet 404 in the requested format" do
    log =
      ExUnit.CaptureLog.capture_log(fn ->
        conn = build_conn() |> Plug.Conn.put_req_header("accept", "application/json")

        assert json_response(get(conn, "/missing"), 404) == %{
                 "errors" => %{"detail" => "Not Found"}
               }

        assert html_response(get(build_conn(), "/missing"), 404) == "Not Found"
      end)

    refute log =~ "Could not render errors"
    refute log =~ "Converted error Phoenix.Router.NoRouteError"
  end

  test "the persistent cookie returns to the workspace and cannot be replayed after logout" do
    for table <- ~w(sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    {:ok, code} = Identity.setup()
    email = "owner@example.org"
    password = "twelve or more characters"
    {:ok, _} = Identity.redeem(code, email, password)
    signed_in = post(build_conn(), "/login", %{email: email, password: password})
    assert %{max_age: 34_560_000, value: cookie} = signed_in.resp_cookies["_aldercove"]
    restored = build_conn() |> Plug.Test.put_req_cookie("_aldercove", cookie) |> get("/")
    assert redirected_to(restored) == "/workspace"
    assert restored.resp_cookies["_aldercove"].max_age == 34_560_000
    signed_out = post(restored, "/logout")
    assert signed_out.resp_cookies["_aldercove"].max_age == 0
    replayed = build_conn() |> Plug.Test.put_req_cookie("_aldercove", cookie) |> get("/")
    assert html_response(replayed, 200) =~ "/login"
  end

  test "German login, live invitation and session revocation" do
    for table <- ~w(sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    {:ok, code} = Identity.setup()
    email = "owner@example.org"
    password = "twelve or more characters"
    {:ok, _} = Identity.redeem(code, email, password)
    conn = get(build_conn(), "/?lang=de")
    assert html_response(conn, 200) =~ "Anmelden"
    conn = post(conn, "/login", %{email: email, password: password})
    assert redirected_to(conn) == "/workspace"
    token = Plug.Conn.get_session(conn, :token)
    {:ok, view, html} = live(conn, "/workspace")
    assert html =~ "Anwendungen"

    refute has_element?(view, "#app-scanner")
    assert has_element?(view, "#app-medication", "Medikationsplan")
    refute has_element?(view, "#app-accounts")
    view |> element("#app-settings") |> render_click()
    assert_patch(view, "/workspace/settings")

    for slug <- ~w(accounts roles activity organization profile) do
      assert has_element?(view, "#app-#{slug}")
    end

    refute has_element?(view, ".mishka-gervaz-table")
    view |> element("#app-accounts") |> render_click()
    assert_patch(view, "/workspace/settings/accounts")
    refute html =~ token
    render_async(view, 2000)
    refute render(view) =~ token
    assert has_element?(view, "#accounts.mishka-gervaz-table .gervaz-row", email)
    refute has_element?(view, "#activity")
    view |> element("#accounts [phx-value-column=state]") |> render_click()
    render_async(view, 2000)
    assert has_element?(view, "#accounts .gervaz-row", "Aktiv")

    assert view
           |> form("form[phx-submit=invite_member]", email: "hello@example.org")
           |> render_submit() =~ "vertraulich"

    render_async(view, 2000)
    assert has_element?(view, "#accounts .gervaz-row", "hello@example.org")
    assert has_element?(view, "code")
    view |> element("#all-settings") |> render_click()
    refute has_element?(view, "code")
    view |> element("#app-accounts") |> render_click()
    render_async(view, 2000)
    refute has_element?(view, "code")
    assert has_element?(view, "#accounts [phx-value-event=renew][data-confirm]")
    refute has_element?(view, "#accounts [phx-value-event=suspend]")
    view |> element("#accounts [phx-value-event=manage_roles]") |> render_click()
    assert has_element?(view, "#account-details", "hello@example.org")
    view |> element("#accounts [phx-value-event=revoke_invitation]") |> render_click()
    refute has_element?(view, "#account-details")
    render_async(view, 2000)
    refute has_element?(view, "#accounts .gervaz-row", "hello@example.org")

    render_patch(view, "/workspace/settings/activity")
    render_async(view, 2000)
    assert has_element?(view, "#activity.mishka-gervaz-table .gervaz-row", "Konto aktiviert")
    assert has_element?(view, "#activity [phx-value-column=operation]", "Aktion")
    assert has_element?(view, "#activity .gervaz-row", "Einladung erstellt")
    assert has_element?(view, "#activity .gervaz-row", "Einladung widerrufen")
    assert has_element?(view, "#activity .activity-reference summary", email)
    assert has_element?(view, "#activity .activity-reference summary", ~r/^Konto$/)
    refute render(view) =~ "hello@example.org"
    render_patch(view, "/workspace/settings/roles")
    assert has_element?(view, "form[phx-submit=define_role]")
    render_patch(view, "/workspace/settings/organization")
    assert has_element?(view, "form[phx-submit=set_brand]")
    Identity.sign_out(token)
    assert_redirect(view, "/")
  end

  test "language belongs to the signed-in account across sessions" do
    for table <- ~w(sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    {:ok, code} = Identity.setup()
    email = "owner@example.org"
    password = "a temporary password"
    {:ok, _} = Identity.redeem(code, email, password)
    {:ok, owner} = Identity.sign_in(email, password)

    {:ok, invitation} =
      Aldercove.Account
      |> Ash.ActionInput.for_action(:invite_member, %{email: "member@example.org"}, actor: owner)
      |> Ash.run_action()

    {:ok, _} = Identity.redeem(invitation, "member@example.org", password)
    {:ok, member} = Identity.sign_in("member@example.org", password)
    conn = init_test_session(build_conn(), %{"token" => member})
    assert {:error, _} = Identity.set_language(nil, "de")
    assert {:error, _} = Identity.set_language(member, "invalid")
    assert {:ok, %{id: id}} = Identity.current(owner)
    result = post(conn, "/profile/language", %{language: "de", id: id})
    assert redirected_to(result) == "/workspace/settings/profile"
    assert {:ok, %{language: nil}} = Identity.current(owner)

    fresh = post(build_conn(), "/login", %{email: "member@example.org", password: password})
    {:ok, view, html} = live(fresh, "/workspace/settings/profile")
    assert html =~ "Sprache speichern"
    assert has_element?(view, "select[name=language] option[selected]", "Deutsch")
    assert {:ok, "en"} = Identity.set_language(member, "en")
    assert html_response(get(conn, "/workspace/settings/profile"), 200) =~ "Save language"
  end

  test "paginated tables deny members and revoked sessions" do
    for table <- ~w(sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    {:ok, code} = Identity.setup()
    password = "a temporary password"
    {:ok, _} = Identity.redeem(code, "admin@example.org", password)
    {:ok, admin} = Identity.sign_in("admin@example.org", password)

    for i <- 1..21 do
      email = "test#{i}@example.org"

      {:ok, invitation} =
        Aldercove.Account
        |> Ash.ActionInput.for_action(:invite_member, %{email: email}, actor: admin)
        |> Ash.run_action()

      if i == 1, do: Identity.redeem(invitation, email, password)
    end

    {:ok, member} = Identity.sign_in("test1@example.org", password)

    {:ok, view, _} =
      build_conn()
      |> init_test_session(%{"token" => admin, "lang" => "de"})
      |> live("/workspace/settings/accounts")

    render_async(view, 2000)
    assert has_element?(view, "#accounts [phx-click=load_more]", "Mehr laden")
    refute has_element?(view, "#accounts .gervaz-row", "admin@example.org")
    view |> element("#accounts [phx-click=load_more]") |> render_click()
    render_async(view, 2000)
    assert has_element?(view, "#accounts .gervaz-row", "admin@example.org")
    refute has_element?(view, "#accounts [phx-click=load_more]")
    :ok = Identity.sign_out(admin)
    assert_redirect(view, "/")

    for actor <- [member, admin], resource <- [Aldercove.Account, Aldercove.Event] do
      query = Ash.Query.for_read(resource, :browse, %{}, actor: actor)
      assert {:error, %Ash.Error.Forbidden{}} = Ash.read(query, page: [limit: 20])
    end

    {:ok, view, _} = build_conn() |> init_test_session(%{"token" => member}) |> live("/workspace")
    refute has_element?(view, ".mishka-gervaz-table")
    refute has_element?(view, "#app-scanner")
    refute has_element?(view, "#app-medication")
    view |> element("#app-settings") |> render_click()
    assert has_element?(view, "#app-profile", "My profile")
    refute has_element?(view, "#app-accounts")
    view |> element("#app-profile") |> render_click()
    assert has_element?(view, "form[action='/profile']")

    for slug <-
          ~w(accounts activity roles organization unknown scanner medication settings/accounts) do
      conn = build_conn() |> init_test_session(%{"token" => member})
      assert {:error, {:redirect, %{to: "/workspace"}}} = live(conn, "/workspace/#{slug}")
    end
  end
end
