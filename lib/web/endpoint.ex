defmodule Aldercove.Web.Endpoint do
  use Phoenix.Endpoint, otp_app: :aldercove

  @session [
    store: :cookie,
    key: "_aldercove",
    signing_salt: "session-sign",
    encryption_salt: "session-encrypt",
    max_age: 400 * 24 * 60 * 60,
    http_only: true,
    same_site: "Strict",
    secure: Mix.env() == :prod
  ]
  socket("/live", Phoenix.LiveView.Socket, websocket: [connect_info: [session: @session]])
  plug(Plug.Static, at: "/html_assets", from: :phoenix_html, only: ["phoenix_html.js"])
  plug(Plug.Static, at: "/phoenix", from: :phoenix, only: ["phoenix.min.js"])

  plug(Plug.Static,
    at: "/live_assets",
    from: :phoenix_live_view,
    only: ["phoenix_live_view.min.js"]
  )

  plug(Plug.Static, at: "/", from: :aldercove, only: ["app.js", "app.css", "mark.svg"])
  plug(:parse_form)
  defp parse_form(%{request_path: "/api/scans"} = conn, _), do: conn

  defp parse_form(conn, _),
    do: Plug.Parsers.call(conn, Plug.Parsers.init(parsers: [:urlencoded], length: 16384))

  plug(Plug.Session, @session)
  plug(Aldercove.Web.Router)
end

defmodule Aldercove.Web.ErrorHTML do
  def render(template, _), do: Phoenix.Controller.status_message_from_template(template)
end

defmodule Aldercove.Web.ErrorJSON do
  def render(template, _) do
    %{errors: %{detail: Phoenix.Controller.status_message_from_template(template)}}
  end
end

defmodule Aldercove.Web.Gettext do
  use Gettext.Backend, otp_app: :aldercove
end
