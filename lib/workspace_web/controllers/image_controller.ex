defmodule WorkspaceWeb.ImageController do
  use WorkspaceWeb, :controller
  alias Workspace.{Accounts.Avatar, Branding}

  def avatar(conn, _) do
    case Avatar.get(conn.assigns.current_user) do
      {:ok, image} -> png(conn, image)
      {:error, :not_found} -> send_resp(conn, 404, "")
      {:error, :forbidden} -> WorkspaceWeb.Authorization.deny(conn)
    end
  end

  def logo(conn, _) do
    case Branding.logo() do
      nil -> redirect(conn, to: ~p"/images/workspace.png")
      image -> png(conn, image)
    end
  end

  defp png(conn, image) do
    conn |> put_resp_content_type("image/png", nil) |> send_resp(200, image)
  end
end
