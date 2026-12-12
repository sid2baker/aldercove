defmodule WorkspaceWeb.RequestLog do
  @moduledoc "Log route templates and timings without request paths, form data or cookies."
  import Plug.Conn
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    started = System.monotonic_time(:microsecond)

    register_before_send(conn, fn conn ->
      unless conn.request_path == "/health" and conn.status == 200 do
        duration = (System.monotonic_time(:microsecond) - started) / 1000
        level = if conn.status >= 500, do: :error, else: :info

        Logger.log(level, "HTTP request",
          event: "http.request",
          method: conn.method,
          route: route(conn),
          status: conn.status,
          duration_ms: duration
        )
      end

      conn
    end)
  end

  defp route(conn) do
    case Phoenix.Router.route_info(
           WorkspaceWeb.Router,
           conn.method,
           conn.path_info,
           conn.host
         ) do
      %{route: route} -> route
      :error -> "unmatched"
    end
  end
end
