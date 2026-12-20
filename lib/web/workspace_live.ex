defmodule Aldercove.Web.WorkspaceLive do
  use Phoenix.LiveView
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.{Account, Identity, Brand, Role, Event, Secrets}

  alias Aldercove.Web.{Applications, Cleanup}
  alias Aldercove.{Scanning.Document, Medication.Plan}
  import Aldercove.Web.TableCells, only: [label: 1]
  alias MishkaGervaz.Table.Web.Live, as: Table

  @operations ~w(invite_member renew recover suspend reactivate revoke_invitation assign_roles define_role set_brand)a

  def mount(_, _, socket) do
    if connected?(socket), do: Phoenix.PubSub.subscribe(Aldercove.PubSub, "scans")
    {:ok, assign(socket, app: nil, scans_table: 0, cases_table: 0)}
  end

  def handle_params(params, _uri, socket) do
    {:noreply, refresh(socket, params["section"] || params["app"])}
  end

  def handle_info(:refresh, socket), do: {:noreply, refresh(socket)}

  def handle_info(:scans_changed, socket) do
    if socket.assigns.app == "activity",
      do: send_update(Table, id: "activity", gervaz_refresh: true)

    {:noreply, socket}
  end

  # Remount the affected table so even a select-all selection is cleared.
  def handle_info({:deleted, resource, _}, %{assigns: %{app: "data"}} = socket) do
    key = if resource == Document, do: :scans_table, else: :cases_table
    {:noreply, update(socket, key, &(&1 + 1))}
  end

  def handle_info({:deleted, _, _}, socket), do: handle_info(:scans_changed, socket)

  def handle_info({:row_action, "delete_scan", %{"id" => id}}, socket),
    do: handle_info({:bulk_action, :delete_scans, [id]}, socket)

  def handle_info({:row_action, "delete_case", %{"id" => id}}, socket),
    do: handle_info({:bulk_action, :delete_cases, [id]}, socket)

  def handle_info({:bulk_action, action, ids}, %{assigns: %{app: "data"}} = socket)
      when action in [:delete_scans, :delete_cases] do
    id = if action == :delete_scans, do: "cleanup-scans", else: "cleanup-cases"
    send_update(Cleanup, id: id, selection: ids)
    {:noreply, socket}
  end

  def handle_info({:bulk_action, _, _}, socket), do: {:noreply, socket}

  def handle_info({:row_action, "manage_roles", %{"id" => id}}, socket) do
    token = socket.assigns.token

    with true <- Ash.can?({Account, :assign_roles}, token),
         {:ok, user} when not is_nil(user) <- Ash.get(Account, id, actor: token),
         true <- user.id != socket.assigns.actor.id and user.kind != :owner,
         {:ok, roles} <- Ash.read(Role, actor: token) do
      {:noreply, assign(socket, selected: user, roles: roles, code: nil, message: nil)}
    else
      _ -> {:noreply, refresh(socket)}
    end
  end

  def handle_info({:row_action, name, %{"id" => id}}, socket)
      when name in ~w(renew revoke_invitation recover suspend reactivate) do
    handle_event(name, %{"id" => id}, socket)
  end

  def handle_info({:row_action, _, _}, socket), do: {:noreply, socket}

  def handle_event("dismiss", _, socket),
    do: {:noreply, assign(socket, code: nil, message: nil, selected: nil)}

  def handle_event(name, params, socket) do
    token = socket.assigns.token

    with action when not is_nil(action) <- Enum.find(@operations, &(Atom.to_string(&1) == name)),
         {resource, args} <- command(action, params),
         {:ok, result} <-
           resource |> Ash.ActionInput.for_action(action, args, actor: token) |> Ash.run_action() do
      Phoenix.PubSub.broadcast_from(Aldercove.PubSub, self(), "access", :refresh)
      code = if action in [:invite_member, :renew, :recover], do: result
      {:noreply, assign(refresh(socket), code: code, message: gettext("Saved"))}
    else
      _ ->
        {:noreply,
         assign(refresh(socket),
           message: gettext("Action failed. Check your permissions and try again.")
         )}
    end
  end

  defp command(:set_brand, params), do: {Brand, params}
  defp command(:define_role, params), do: {Role, params}

  defp command(:assign_roles, params),
    do:
      {Account,
       params
       |> Map.put_new("role_ids", [])
       |> Map.put("id", params["account_id"])
       |> Map.delete("account_id")}

  defp command(_, params), do: {Account, Map.drop(params, ["value"])}

  defp refresh(socket) do
    slug = socket.assigns.app

    socket = refresh(socket, slug)

    if connected?(socket) and is_nil(socket.redirected) and slug in ["accounts", "activity"] do
      send_update(Table, id: slug, gervaz_refresh: true)
    end

    socket
  end

  defp refresh(socket, slug) do
    %{token: token, actor: actor} = socket.assigns
    apps = Applications.available(actor.grants)
    settings = Applications.settings(actor.grants)

    pages = if slug == "settings", do: apps, else: settings
    current = Enum.find(pages, &(&1.slug == slug))

    with true <- is_nil(slug) or not is_nil(current),
         {:ok, roles} <-
           if(slug == "roles", do: Ash.read(Role, actor: token), else: {:ok, []}) do
      {name, version} = Aldercove.Web.Layout.brand()

      assign(socket,
        apps: apps,
        settings: settings,
        app: slug,
        current: current,
        selected: nil,
        roles: roles,
        name: name,
        version: version,
        message: nil,
        code: nil
      )
    else
      _ -> redirect(socket, to: "/workspace")
    end
  end

  def render(assigns) do
    ~H"""
    <Applications.bar name={@name} actor={@actor}/>
    <Applications.launcher :if={is_nil(@app)} apps={@apps} settings={false} prefix="/workspace/"/>
    <div :if={@current} class="app-title">
      <.link id="all-apps" patch="/workspace">← {gettext("Applications")}</.link>
      <.link :if={@app != "settings"} id="all-settings" patch="/workspace/settings"> / {gettext("Settings")}</.link>
      <h1>{@current.title}</h1>
    </div>
    <Applications.launcher :if={@app == "settings"} apps={@settings} settings={true} prefix="/workspace/settings/"/>
    <section :if={@app == "profile"}>
      <.form for={%{}} action="/profile/language" method="post">
        <label>{gettext("Language")}
          <select name="language">
            <option value="en" selected={Gettext.get_locale() == "en"}>English</option>
            <option value="de" selected={Gettext.get_locale() == "de"}>Deutsch</option>
          </select>
        </label>
        <button>{gettext("Save language")}</button>
      </.form>
    </section>
    <section :if={@app == "profile"}>
      <.form for={%{}} action="/profile" method="post">
        <label>{gettext("Email")}<input type="email" name="email" autocomplete="username" required/></label>
        <label>{gettext("Current password")}<input type="password" name="current" autocomplete="current-password" required/></label>
        <label>{gettext("New password (optional)")}<input type="password" name="password" autocomplete="new-password"/></label>
        <button>{gettext("Save")}</button>
      </.form>
    </section>
    <section :if={@message} role="status">
      <strong>{@message}</strong>
      <p :if={@code}>{gettext("Deliver this code privately. It is shown only once.")} <code>{@code}</code></p>
      <button phx-click="dismiss">{gettext("Close")}</button>
    </section>
    <section :if={@app == "organization"}>
      <form phx-submit="set_brand">
        <input type="hidden" name="version" value={@version}/>
        <label>{gettext("Organization name")}<input name="name" value={@name} maxlength="80" required/></label>
        <button>{gettext("Save")}</button>
      </form>
    </section>
    <section :if={@app == "accounts"}>
      <.live_component module={Table} id="accounts" resource={Account} current_user={Map.put(@actor, :token, @token)}>
        <:before_table>
          <form :if={"users.invite" in @actor.grants} phx-submit="invite_member">
            <label>{gettext("Email")}<input type="email" name="email" required/></label>
            <button>{gettext("Invite")}</button>
          </form>
          <article :if={@selected} id="account-details">
            <% user = @selected %>
            <button phx-click="dismiss">{gettext("Close")}</button>
            <strong>{Secrets.open(user.email,"email")}</strong> · {label(user.kind)} · {label(user.state)}
            <h2>{gettext("Assign roles")}</h2>
            <form phx-submit="assign_roles">
              <input type="hidden" name="account_id" value={user.id}/>
              <select name="kind" aria-label={gettext("Base role")}>
                <option value="member">{label(:member)}</option>
                <option :if={@actor.kind in [:owner,:admin]} value="admin" selected={user.kind == :admin}>{label(:admin)}</option>
              </select>
              <label :for={role <- @roles}><input type="checkbox" name="role_ids[]" value={role.id} checked={role.id in user.role_ids}/>{Secrets.open(role.name,"role")}</label>
              <button>{gettext("Save")}</button>
            </form>
          </article>
        </:before_table>
      </.live_component>
    </section>
    <section :if={@app == "roles"}>
      <h2>{gettext("Base role")}</h2>
      <p><strong>{label(:admin)}</strong> · {gettext("Access to all applications")}</p>
      <p><strong>{label(:member)}</strong> · {gettext("Profile and assigned permissions")}</p>
      <article :for={role <- @roles}>
        <strong>{Secrets.open(role.name,"role")}</strong>
        <p>{Enum.map_join(role.permissions,", ", &label/1)}</p>
      </article>
    </section>
    <section :if={@app == "roles" and "roles.manage" in @actor.grants}>
      <h2>{gettext("Create role")}</h2>
      <form phx-submit="define_role">
        <label>{gettext("Role name")}<input name="name" required/></label>
        <label :for={permission <- Identity.permissions()}><input type="checkbox" name="permissions[]" value={permission}/>{label(permission)}</label>
        <button>{gettext("Save")}</button>
      </form>
    </section>
    <section :if={@app == "data" && "scans.delete" in @actor.grants} class="data-table" id="scans">
      <h2>{gettext("Scans")}</h2>
      <.live_component module={Cleanup} id="cleanup-scans" resource={Document} token={@token} admin={true}/>
      <.live_component module={Table} id={"scans-#{@scans_table}"} resource={Document} current_user={Map.put(@actor, :token, @token)}/>
    </section>
    <section :if={@app == "data" && "medication.delete" in @actor.grants} class="data-table" id="cases">
      <h2>{gettext("Medication cases")}</h2>
      <.live_component module={Cleanup} id="cleanup-cases" resource={Plan} token={@token} admin={true}/>
      <.live_component module={Table} id={"cases-#{@cases_table}"} resource={Plan} current_user={Map.put(@actor, :token, @token)}/>
    </section>
    <section :if={@app == "activity"}>
      <.live_component module={Table} id="activity" resource={Event} current_user={@token}/>
    </section>
    """
  end
end
