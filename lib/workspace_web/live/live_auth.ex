defmodule WorkspaceWeb.LiveAuth do
  @moduledoc "Authorize each live interaction and expire idle views without polling."
  use WorkspaceWeb, :verified_routes
  import Phoenix.Component
  import Phoenix.LiveView
  require Logger

  alias Workspace.{Access, Accounts, Branding, Changes}
  alias WorkspaceWeb.Modules

  def on_mount(:default, _params, session, socket) do
    if connected?(socket) do
      Changes.subscribe(:sessions)
      Changes.subscribe(:branding)
      # Reconnecting a dormant tab must not count as activity.
      navigate? = get_connect_params(socket)["_mounts"] == 0

      socket =
        socket
        |> assign(:branding, Branding.current())
        |> put_private(:session_hash, Accounts.session_hash(session["token"]))
        |> put_private(:initial_params, true)
        |> attach_hook(:auth, :handle_params, &params/3)
        |> attach_hook(:auth, :handle_event, &event/3)
        |> attach_hook(:auth, :handle_info, &info/2)

      with {:cont, socket} <- check(socket, navigate?) do
        Changes.subscribe_account(socket.assigns.current_user.id)
        {:cont, socket}
      end
    else
      # The browser pipeline already authorized this HTTP render.
      socket =
        socket
        |> assign_new(:current_user, fn -> nil end)
        |> assign_new(:branding, &Branding.current/0)
        |> assign(:deadline, nil)

      authorize(socket, socket.assigns.current_user)
    end
  end

  defp params(_, _, %{private: %{initial_params: true}} = socket),
    do: {:cont, put_private(socket, :initial_params, false)}

  defp params(_, _, socket), do: check(socket, true)

  defp event("activity", _, socket), do: halt(check(socket, true))
  defp event(_, _, socket), do: check(socket, true)

  defp info(:recheck_session, socket), do: halt(check(socket, false))

  defp info(:branding_changed, socket) do
    with {:cont, socket} <- check(socket, false) do
      {:halt, assign(socket, :branding, Branding.current())}
    end
  end

  defp info(_, socket), do: check(socket, false)

  defp halt({_, socket}), do: {:halt, socket}

  defp check(socket, touch?) do
    case Accounts.session(socket.private.session_hash, touch?) do
      nil -> {:halt, redirect(socket, to: ~p"/login")}
      {user, deadline} -> authorize(schedule(socket, deadline), user)
    end
  end

  defp schedule(%{assigns: %{deadline: deadline}} = socket, deadline), do: socket

  defp schedule(socket, deadline) do
    if old = socket.private[:expiry_timer], do: Process.cancel_timer(old)

    timer =
      Process.send_after(
        self(),
        :recheck_session,
        max(1, deadline - System.system_time(:millisecond))
      )

    socket |> put_private(:expiry_timer, timer) |> assign(:deadline, deadline)
  end

  defp authorize(socket, actor) do
    permission = Modules.permission(socket.view, socket.assigns.live_action)
    Logger.metadata(actor_id: actor && actor.id)

    if Access.allowed?(actor, permission) do
      {feature, _} = permission

      {:cont,
       assign(socket,
         current_user: actor,
         current_module: feature,
         modules: Modules.visible_to(actor)
       )}
    else
      Logger.warning("Access denied", event: "access.denied", permission: inspect(permission))
      {:halt, redirect(socket, to: ~p"/")}
    end
  end
end
