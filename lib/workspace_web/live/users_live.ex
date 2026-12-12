defmodule WorkspaceWeb.UsersLive do
  use WorkspaceWeb, :live_view
  alias Workspace.{Access, Accounts, Changes}
  alias WorkspaceWeb.AdminParams

  @impl true
  def mount(_, _, socket) do
    if connected?(socket), do: Changes.subscribe(:users)

    {:ok,
     socket
     |> assign(page_title: "Nutzerverwaltung", invitation: nil, form: to_form(%{}))
     |> load()}
  end

  @impl true
  def handle_params(params, _, socket) do
    {:noreply, assign(socket, :table, table_state(params, statuses()))}
  end

  @impl true
  def handle_event("done", _, socket), do: {:noreply, assign(socket, :invitation, nil)}

  def handle_event("invite", params, socket) do
    case Accounts.invite(socket.assigns.current_user, params["email"]) do
      {:ok, link} ->
        {:noreply, socket |> push_event("discard", %{key: "invite"}) |> show_link(link, :invite)}

      {:error, reason} when reason in [:already_exists, :invalid_email] ->
        message =
          if reason == :already_exists,
            do: "Für diese Adresse besteht bereits ein Konto oder eine Einladung.",
            else: "Gib eine gültige E-Mail-Adresse ein."

        {:noreply, put_flash(socket, :error, message)}

      error ->
        {:noreply, AdminParams.error(socket, error, ~p"/admin/users")}
    end
  end

  def handle_event(action, params, socket)
      when action in ~w(renew recover revoke disable enable) do
    result =
      with {:ok, id, version} <- AdminParams.target(params) do
        actor = socket.assigns.current_user

        case action do
          "renew" -> Accounts.renew_invitation(actor, id, version)
          "recover" -> Accounts.issue_recovery(actor, id, version)
          "revoke" -> Accounts.revoke_invitation(actor, id, version)
          _ -> Accounts.set_enabled(actor, id, version, action == "enable")
        end
      end

    case result do
      {:ok, %{} = link} ->
        {:noreply, show_link(socket, link, if(action == "renew", do: :invite, else: :recovery))}

      {:ok, _} ->
        messages = %{
          "revoke" => "Einladung zurückgezogen.",
          "enable" => "Konto aktiviert.",
          "disable" => "Konto deaktiviert."
        }

        {:noreply,
         socket |> put_flash(:info, messages[action]) |> assign(:invitation, nil) |> load()}

      error ->
        {:noreply, AdminParams.error(socket, error, ~p"/admin/users")}
    end
  end

  @impl true
  def handle_info(:administration_changed, socket), do: {:noreply, load(socket)}
  def handle_info(:link_expired, socket), do: {:noreply, load(socket)}

  defp show_link(socket, link, kind) do
    path = if kind == :invite, do: ~p"/register", else: ~p"/recover"
    url = WorkspaceWeb.Endpoint.url() <> path <> "#" <> link.code

    socket
    |> clear_flash()
    |> assign(:invitation, %{link: url, email: link.email, kind: kind, version: link.version})
    |> load()
  end

  defp load(socket) do
    actor = socket.assigns.current_user
    {:ok, rows} = Accounts.list_users(actor)
    users = Enum.map(rows, &Map.put(&1, :actions, actions(actor, &1)))

    socket
    |> schedule_expiry(users)
    |> assign(
      invitation: current_link(socket.assigns.invitation, users),
      total: length(rows),
      counts: Enum.frequencies_by(rows, & &1.status),
      can_invite: Access.allowed?(actor, {:users, :invite})
    )
    |> stream(:users, users, reset: true)
  end

  # One timer per open list, even when many invitations are pending.
  defp schedule_expiry(socket, users) do
    if timer = socket.private[:link_timer], do: Process.cancel_timer(timer)

    timer =
      if connected?(socket) do
        deadlines =
          for %{link_expires_at: %DateTime{} = at} <- users,
              do: DateTime.to_unix(at, :millisecond)

        if deadlines != [] do
          delay = Enum.min(deadlines) - System.system_time(:millisecond)
          Process.send_after(self(), :link_expired, max(delay, 1))
        end
      end

    put_private(socket, :link_timer, timer)
  end

  defp current_link(nil, _), do: nil

  defp current_link(link, users) do
    action = if link.kind == :invite, do: :invite, else: :reset

    user = Enum.find(users, &(&1.email == link.email))

    if user && user.link_expires_at && user.version == link.version && action in user.actions,
      do: link
  end

  defp actions(_, %{manageable: false}), do: []

  defp actions(actor, user) do
    actions =
      case user.status do
        :active -> [:reset, :disable]
        :disabled -> [:disable]
        pending when pending in [:pending, :expired] -> [:invite, :revoke]
      end

    allowed = Enum.filter(actions, &Access.allowed?(actor, {:users, &1}))
    if Access.allowed?(actor, {:roles, :assign}), do: [:assign | allowed], else: allowed
  end

  defp statuses do
    [
      active: %{label: "Aktiv", kind: :success},
      pending: %{label: "Eingeladen", kind: :info},
      expired: %{label: "Abgelaufen", kind: :warning},
      disabled: %{label: "Deaktiviert", kind: :warning}
    ]
  end

  attr :email, :string, required: true

  defp address(assigns) do
    [name, domain] = String.split(assigns.email, "@", parts: 2)
    assigns = assign(assigns, name: name, domain: domain)

    ~H"""
    {@name}<wbr />@{@domain}
    """
  end

  attr :user, :map, required: true
  attr :event, :string, required: true
  attr :confirm, :string, required: true
  slot :inner_block, required: true

  defp user_action(assigns) do
    ~H"""
    <.form
      for={%{}}
      id={"#{@event}-#{@user.id}"}
      method="post"
      phx-submit={@event}
      data-confirm={@confirm}
    >
      <input type="hidden" name="target_id" value={@user.id} />
      <input type="hidden" name="version" value={@user.version} />
      <.button type="submit" variant={:text}>{render_slot(@inner_block)}</.button>
    </.form>
    """
  end
end
