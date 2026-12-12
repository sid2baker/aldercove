defmodule WorkspaceWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :workspace

  @session_options [
    store: :cookie,
    key: "_workspace",
    signing_salt: "cCvjbek1",
    same_site: "Lax",
    http_only: true
  ]

  socket "/live", Phoenix.LiveView.Socket,
    websocket: [connect_info: [session: @session_options], max_frame_size: 65_536]

  plug Plug.Static, at: "/vendor", from: :phoenix, only: ["phoenix.min.js"]
  plug Plug.Static, at: "/vendor", from: :phoenix_live_view, only: ["phoenix_live_view.min.js"]

  plug Plug.Static,
    at: "/",
    from: :workspace,
    only: WorkspaceWeb.static_paths()

  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :workspace
  end

  plug Plug.RequestId
  plug WorkspaceWeb.RequestLog
  plug Plug.Parsers, parsers: [:urlencoded], length: 16_384
  plug Plug.Head
  plug :session
  plug WorkspaceWeb.Router

  defp session(conn, _opts) do
    secure = config(:url)[:scheme] == "https"
    Plug.Session.call(conn, Plug.Session.init(Keyword.put(@session_options, :secure, secure)))
  end
end
