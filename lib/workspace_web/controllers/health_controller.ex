defmodule WorkspaceWeb.HealthController do
  use WorkspaceWeb, :controller

  def show(conn, _) do
    case Workspace.Repo.query("SELECT 1 FROM users LIMIT 1") do
      {:ok, %{rows: [[1]]}} -> text(conn, "ok")
      _ -> conn |> put_status(503) |> text("unavailable")
    end
  end
end
