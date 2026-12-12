defmodule WorkspaceWeb.AdministrationTest do
  use WorkspaceWeb.ConnCase
  alias Workspace.{Access, Accounts, Accounts.Session, Branding, Icon, Repo, Roles}
  alias WorkspaceWeb.{Modules, Router}

  @owner "admin@example.org"
  @member "member@example.org"
  @pass "an example passphrase"

  setup do
    {:ok, setup} = Accounts.issue_admin_code(:setup)
    {:ok, _} = Accounts.set_password(:setup, password(@owner, setup))
    {:ok, {owner, token}} = Accounts.log_in(@owner, @pass)
    {:ok, %{code: code}} = Accounts.invite(owner, @member)
    {:ok, id} = Accounts.set_password(:register, password(@member, code))
    {:ok, {_, session}} = Accounts.log_in(@member, @pass)

    %{
      owner: owner,
      id: id,
      admin: init_test_session(build_conn(), token: token),
      member: init_test_session(build_conn(), token: session)
    }
  end

  test "live navigation shares the signed-in workspace and normal logout closes other views", c do
    {:ok, users, _} = live(c.admin, ~p"/admin/users")
    assert has_element?(users, ~s(nav a[aria-current="page"]), "Nutzer")
    assert has_element?(users, ~s(nav a[data-phx-link="redirect"][href="/admin/roles"]))

    {:ok, roles, _} =
      users
      |> element("nav a", "Rollen")
      |> render_click()
      |> follow_redirect(c.admin, ~p"/admin/roles")

    assert has_element?(roles, ~s(nav a[aria-current="page"]), "Rollen")
    assert has_element?(roles, ~s(form[action="/logout"][method="post"]))

    log =
      ExUnit.CaptureLog.capture_log([metadata: [:event]], fn ->
        assert redirected_to(post(c.admin, ~p"/logout")) == "/login"
        post(c.conn, ~p"/logout")
      end)

    assert length(Regex.scan(~r/session\.ended/, log)) == 1
    assert_redirect(roles, "/login")
  end

  test "a member can update their own picture and remove it across tabs", c do
    {:ok, view, _} = live(c.member, ~p"/account")
    {:ok, other, _} = live(c.member, ~p"/account")
    assert has_element?(view, ".base-role", "Mitglied")
    assert has_element?(view, ~s(#edit-email-form[action="/account/email"][method="post"]))
    assert has_element?(view, ~s(#edit-password-form[action="/account/password"][method="post"]))
    view |> form("#avatar-form") |> render_change()
    upload_picture(view, "#avatar-form")
    view |> form("#avatar-form") |> render_submit()
    assert has_element?(other, "#avatar-editor img")
    assert response(get(c.member, ~p"/account/avatar.png"), 200) != ""
    assert response(get(c.admin, ~p"/account/avatar.png"), 404) == ""
    other |> form("#remove-avatar") |> render_submit()
    refute has_element?(view, "#avatar-editor img")
  end

  test "branding reaches open workspaces and public pages without overwriting another edit", c do
    {:ok, profile, _} = live(c.member, ~p"/account")
    {:ok, editor, _} = live(c.admin, ~p"/admin/branding")
    {:ok, other, _} = live(c.admin, ~p"/admin/branding")
    other |> form("#branding-form", name: "Entwurf") |> render_change()
    upload_picture(editor, "#branding-form")
    editor |> form("#branding-form", name: "Studio am See") |> render_submit()
    assert has_element?(profile, ".brand", "Studio am See")
    assert has_element?(other, ~s(#brand-name[value="Entwurf"]))
    assert has_element?(other, "#branding-form button[disabled]", "Speichern")
    assert Branding.current().has_logo
    assert html_response(get(c.conn, ~p"/login"), 200) =~ "Anmelden · Studio am See"
    other |> element("button", "Neu laden") |> render_click()
    assert has_element?(other, ~s(#brand-name[value="Studio am See"]))
    other |> element("button[phx-click=remove]") |> render_click()
    other |> form("#branding-form") |> render_submit()
    refute Branding.current().has_logo
    assert has_element?(profile, ~s(.brand img[src="/images/workspace.png"]))
  end

  test "a concurrent change to selected role requires reviewing the new permissions", c do
    {:ok, role} = Roles.create(c.owner, %{"name" => "Team", "permissions" => ["users.view"]})
    {:ok, assignment, _} = live(c.admin, ~p"/admin/users/#{c.id}/roles")
    {:ok, editor, _} = live(c.admin, ~p"/admin/roles/#{role.id}/edit")
    editor |> form("#role-form", permissions: ["users.view", "users.invite"]) |> render_submit()
    assert_redirect(editor, ~p"/admin/roles")
    assignment |> form("#assignment-form", roles: [to_string(role.id)]) |> render_submit()
    assert %{"error" => message} = assert_redirect(assignment, ~p"/admin/users")
    assert message =~ "geändert"
    assert {:ok, %{selected: []}} = Roles.assignment(c.owner, c.id)
  end

  test "admins can change base roles without custom roles, revoking open admin pages", c do
    {:ok, roles, _} = live(c.admin, ~p"/admin/roles")
    {:ok, profile, _} = live(c.member, ~p"/account")
    path = ~p"/admin/users/#{c.id}/roles"
    {:ok, assignment, _} = live(c.admin, path)
    assert has_element?(assignment, ~s(input[value="member"][checked]))
    assignment |> form("#assignment-form", base_role: "admin") |> render_submit()
    assert_redirect(assignment, ~p"/admin/users")
    assert has_element?(profile, ".base-role", "Admin")
    assert has_element?(roles, "#base-roles .base-role-row", "2")
    {:ok, brand, _} = live(c.member, ~p"/admin/branding")
    {:ok, assignment, _} = live(c.admin, path)
    assignment |> form("#assignment-form", base_role: "member") |> render_submit()
    assert_redirect(brand, "/")
    refute has_element?(profile, "nav")
    assert response(get(c.member, ~p"/admin/branding"), 403)
  end

  test "passive updates respect both deadlines and real activity extends only idle time", c do
    {:ok, users, _} = live(c.admin, ~p"/admin/users")
    now = DateTime.utc_now(:second)
    seen = DateTime.add(now, -120)
    expiry = DateTime.add(now, 300)
    Repo.update_all(Session, set: [last_seen_at: seen, expires_at: expiry])

    {:ok, _} = Accounts.invite(c.owner, "pending@example.org")
    assert has_element?(users, "#users tr", "pending")
    session = Repo.get_by!(Session, user_id: c.owner.id)
    assert session.last_seen_at == seen

    render_hook(users, "activity")
    session = Repo.get_by!(Session, user_id: c.owner.id)
    assert DateTime.compare(session.last_seen_at, seen) == :gt
    assert session.expires_at == expiry

    assert has_element?(
             users,
             ~s(#workspace[data-deadline="#{DateTime.to_unix(expiry, :millisecond)}"])
           )

    Repo.update_all(Session, set: [last_seen_at: DateTime.add(now, -Session.idle_seconds())])
    send(users.pid, :recheck_session)
    assert_redirect(users, "/login")
  end

  test "a live patch rechecks the absolute deadline", c do
    {:ok, users, _} = live(c.admin, ~p"/admin/users")
    Repo.update_all(Session, set: [expires_at: DateTime.utc_now(:second)])
    render_patch(users, ~p"/admin/users?status=active")
    assert_redirect(users, "/login")
  end

  test "grant changes immediately update open menus and controls and remove lost access", c do
    assert response(get(c.member, ~p"/admin/roles"), 403)
    assert response(get(c.member, ~p"/admin/audit"), 403)
    {:ok, account, _} = live(c.member, ~p"/account")
    refute has_element?(account, "nav")

    fields = %{"name" => "Empfang", "permissions" => ["users.view", "users.invite"]}
    {:ok, editor, _} = live(c.admin, ~p"/admin/roles/new")
    editor |> form("#role-form", fields) |> render_submit()
    assert_redirect(editor, ~p"/admin/roles")
    {:ok, editor, _} = live(c.admin, ~p"/admin/roles/new")
    assert editor |> form("#role-form", fields) |> render_submit() =~ "vergeben"
    {:ok, [role]} = Roles.list(c.owner)

    {:ok, assignment, _} = live(c.admin, ~p"/admin/users/#{c.id}/roles")
    assignment |> form("#assignment-form", roles: [to_string(role.id)]) |> render_submit()
    assert_redirect(assignment, ~p"/admin/users")
    assert has_element?(account, "nav a", "Nutzer")
    assert redirected_to(get(c.member, ~p"/")) == "/admin/users"

    {:ok, users, _} = live(c.member, ~p"/admin/users")
    html = users |> form("#invite-form", email: "test@example.org") |> render_submit()
    assert html =~ "Einladung erneuern"
    refute html =~ "Zurückziehen"
    refute html =~ "/admin/roles"
    refute html =~ "/admin/audit"
    users |> element("button", "Fertig") |> render_click()
    assert has_element?(users, "#invite-form")

    {:ok, edit, _} = live(c.admin, ~p"/admin/roles/#{role.id}/edit")
    edit |> form("#role-form", name: "Lesen", permissions: ["users.view"]) |> render_submit()
    assert_redirect(edit, ~p"/admin/roles")
    refute has_element?(users, "#invite-form")
    assert html_response(get(c.admin, ~p"/admin/roles"), 200) =~ "Lesen"
    audit = html_response(get(c.admin, ~p"/admin/audit?event=role.updated"), 200)
    assert audit =~ "users.invite"
    refute audit =~ @member

    {:ok, assignment, _} = live(c.admin, ~p"/admin/users/#{c.id}/roles")
    assignment |> form("#assignment-form", roles: []) |> render_submit()
    assert_redirect(users, "/")
    refute has_element?(account, "nav")
    assert response(get(c.member, ~p"/admin/users"), 403)
  end

  test "invalid edits keep the original role intact and preserve valid form selections", c do
    {:ok, role} = Roles.create(c.owner, %{"name" => "Team", "permissions" => ["audit.view"]})
    {:ok, edit, _} = live(c.admin, ~p"/admin/roles/#{role.id}/edit")

    assert edit |> form("#role-form", name: " ", permissions: ["audit.view"]) |> render_submit() =~
             "Bitte prüfe"

    assert has_element?(edit, ~s(input[value="audit.view"][checked]))

    assert edit
           |> form("#role-form", name: "Team", permissions: ["users.reset"])
           |> render_submit() =~ "Leserecht"

    assert edit |> form("#role-form", name: "Team", permissions: []) |> render_submit() =~
             "mindestens ein Recht"

    assert {:ok, ^role} = Roles.get(c.owner, role.id)
  end

  test "admin-assisted recovery, disabling and enabling a regular account", c do
    {:ok, member, _} = live(c.member, ~p"/account")
    {:ok, users, _} = live(c.admin, ~p"/admin/users")
    html = users |> form("#recover-#{c.id}") |> render_submit()
    [_, code] = Regex.run(~r"/recover#([A-Za-z0-9_-]+)", html)
    assert html =~ "15 Minuten"
    assert html_response(get(c.conn, ~p"/recover"), 200) =~ "Passwort zurücksetzen"
    assert redirected_to(post(c.conn, ~p"/recover", password(@member, code))) == "/login"
    assert_redirect(member, "/login")
    assert redirected_to(get(c.member, ~p"/account")) == "/login"
    assert html_response(post(c.conn, ~p"/recover", password(@member, code)), 422) =~ "ungültig"
    assert users |> form("#disable-#{c.id}") |> render_submit() =~ "wieder aktivieren"
    assert users |> form("#enable-#{c.id}") |> render_submit() =~ "Konto aktiviert"
    assert {:ok, _} = Accounts.log_in(@member, @pass)
  end

  test "expired links disappear and pending rows change without another edit", c do
    {:ok, _} = Accounts.invite(c.owner, "pending@example.org")
    {:ok, users, _} = live(c.admin, ~p"/admin/users")
    users |> form("#recover-#{c.id}") |> render_submit()
    assert has_element?(users, "#invitation")
    assert has_element?(users, "#users [data-status=pending]")

    Repo.update_all(Accounts.User, set: [code_expires_at: DateTime.utc_now(:second)])
    send(users.pid, :link_expired)

    refute has_element?(users, "#invitation")
    assert has_element?(users, "#users [data-status=expired]")
    assert has_element?(users, "#users [data-status=active]")
  end

  test "other tabs get fresh rows without a copy of the active link", c do
    {:ok, users, _} = live(c.admin, ~p"/admin/users")
    {:ok, other, _} = live(c.admin, ~p"/admin/users")
    {:ok, audit, _} = live(c.admin, ~p"/admin/audit")
    audit |> form("#audit-filter", event: "invitation.issued") |> render_change()
    assert_patch(audit, ~p"/admin/audit?event=invitation.issued")
    render_patch(other, ~p"/admin/users?status=pending&page=2")
    assert has_element?(other, ~s(#users-region[data-status="pending"][data-page="2"]))
    users |> form("#invite-form", email: "new@example.org") |> render_submit()
    assert has_element?(users, "#invitation")
    refute has_element?(other, "#invitation")
    assert has_element?(other, "#users tr", "new")
    assert has_element?(audit, "#history tr", "Einladung erstellt")
    other |> form("#users [phx-submit=renew]") |> render_submit()
    refute has_element?(users, "#invitation")
    assert has_element?(other, "#invitation")
  end

  test "open editors keep the version that was originally loaded", c do
    {:ok, role} = Roles.create(c.owner, %{"name" => "Team", "permissions" => ["audit.view"]})
    {:ok, edit, _} = live(c.admin, ~p"/admin/roles/#{role.id}/edit")
    {:ok, _} = Roles.update(c.owner, role.id, role.version, %{"name" => "Newer"})
    edit |> form("#role-form", name: "Older") |> render_submit()
    assert %{"error" => message} = assert_redirect(edit, ~p"/admin/roles")
    assert message =~ "geändert"
    assert {:ok, %{name: "Newer"}} = Roles.get(c.owner, role.id)
  end

  test "the audit filter keeps only known event types in the URL", c do
    assert redirected_to(get(c.admin, ~p"/admin/audit?page=0")) == "/admin/audit"
    assert redirected_to(get(c.admin, ~p"/admin/audit?event=unknown")) == "/admin/audit"
    {:ok, view, _} = live(c.admin, ~p"/admin/audit?event=account.register")
    assert has_element?(view, "#history tr", "Konto registriert")
    refute has_element?(view, "#history tr", "Einladung erstellt")
    view |> form("#audit-filter", event: "") |> render_change()
    assert_patch(view, ~p"/admin/audit")
    assert has_element?(view, "#history tr", "Einladung erstellt")
    view |> form("#audit-filter", event: "") |> render_submit()
    refute_patched(view)
  end

  test "menu entries have matching routes and the correct selected module", c do
    for item <- Modules.visible_to(c.owner) do
      conn = get(c.admin, item.path)
      assert conn.status == 200
      assert conn.assigns.current_module == item.id
    end
  end

  test "every module route declares a known permission", c do
    for route <- Phoenix.Router.routes(Router),
        route.plug == Phoenix.LiveView.Plug do
      path = Regex.replace(~r/:\w+/, route.path, "1")
      conn = dispatch(build_conn(), @endpoint, route.verb, path)
      assert redirected_to(conn) == "/login"
      assert Access.allowed?(c.owner, conn.private[:permission]), route.path
    end
  end

  defp upload_picture(view, selector) do
    pixels = :binary.copy(<<42, 127, 235, 255>>, Icon.size() * Icon.size())
    entry = %{name: "image.rgba", content: pixels, type: "application/octet-stream"}
    view |> file_input(selector, :pixels, [entry]) |> render_upload("image.rgba")
  end

  defp password(email, code),
    do: %{"email" => email, "code" => code, "password" => @pass, "password_confirmation" => @pass}
end
