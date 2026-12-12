defmodule WorkspaceWeb.Authorization do
  @moduledoc "Load the actor on each browser request and enforce the route's declared permission."
  import Plug.Conn
  import Phoenix.Controller, only: [redirect: 2]
  require Logger

  alias Workspace.{Access, Accounts}
  alias WorkspaceWeb.Modules

  def init(opts), do: opts

  def call(conn, opts) do
    conn =
      case conn.private[:phoenix_live_view] do
        {view, opts, _} -> put_private(conn, :permission, Modules.permission(view, opts[:action]))
        nil -> conn
      end

    # Public forms never need to display or refresh another signed-in tab's session.
    actor =
      if conn.private[:permission] != :public or conn.request_path in ["/", "/logout"] do
        Accounts.current_user(get_session(conn, :token), Keyword.get(opts, :touch, true))
      end

    Logger.metadata(actor_id: actor && actor.id)

    conn
    |> assign(:current_user, actor)
    |> assign(:modules, Modules.visible_to(actor))
    |> assign(:current_module, nil)
    |> authorize(actor, conn.private[:permission])
  end

  defp authorize(conn, _, :public), do: conn
  defp authorize(conn, nil, _), do: conn |> redirect(to: "/login") |> halt()

  defp authorize(conn, actor, permission) do
    if Access.allowed?(actor, permission) do
      {feature, _action} = permission
      assign(conn, :current_module, feature)
    else
      deny(conn)
    end
  end

  def deny(conn) do
    Logger.warning("Access denied",
      event: "access.denied",
      permission: inspect(conn.private[:permission])
    )

    conn |> send_resp(403, "Kein Zugriff") |> halt()
  end
end
