defmodule WorkspaceWeb.Router do
  use WorkspaceWeb, :router
  require Logger

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {WorkspaceWeb.Layouts, :root}
    plug :protect_from_forgery

    plug :put_secure_browser_headers, %{
      "content-security-policy" =>
        "default-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'",
      "permissions-policy" => "camera=(), microphone=(), geolocation=()",
      "referrer-policy" => "no-referrer",
      "cache-control" => "no-store"
    }

    plug WorkspaceWeb.Authorization
    plug :load_branding
  end

  pipeline :limited do
    plug :limit_attempts
  end

  pipeline :image do
    plug :fetch_session

    plug :put_secure_browser_headers, %{
      "cache-control" => "no-store",
      "cross-origin-resource-policy" => "same-origin"
    }

    plug WorkspaceWeb.Authorization, touch: false
  end

  scope "/", WorkspaceWeb do
    pipe_through :image
    get "/account/avatar.png", ImageController, :avatar, private: %{permission: {:account, :view}}
    get "/branding/logo.png", ImageController, :logo, private: %{permission: :public}
    get "/favicon.ico", ImageController, :logo, private: %{permission: :public}
  end

  scope "/", WorkspaceWeb do
    get "/health", HealthController, :show
  end

  scope "/", WorkspaceWeb, private: %{permission: :public} do
    pipe_through :browser
    get "/", AccountController, :home
    get "/login", AccountController, :login
    post "/logout", AccountController, :logout
    get "/setup", AccountController, :setup
    get "/register", AccountController, :register
    get "/recover", AccountController, :recover
    get "/reset", AccountController, :reset
  end

  scope "/", WorkspaceWeb, private: %{permission: :public} do
    pipe_through [:browser, :limited]
    post "/login", AccountController, :authenticate
    post "/setup", AccountController, :activate_admin
    post "/register", AccountController, :activate_user
    post "/recover", AccountController, :recover_password
    post "/reset", AccountController, :reset_password
  end

  scope "/account", WorkspaceWeb, private: %{permission: {:account, :manage}} do
    pipe_through [:browser, :limited]
    post "/email", AccountController, :change_email
    post "/password", AccountController, :change_password
  end

  scope "/", WorkspaceWeb do
    pipe_through :browser

    live_session :workspace,
      on_mount: [WorkspaceWeb.LiveAuth],
      layout: {WorkspaceWeb.Layouts, :app} do
      live "/account", AccountLive, :index
      live "/admin/users", UsersLive, :index
      live "/admin/users/:id/roles", AssignmentLive, :edit
      live "/admin/roles", RolesLive, :index
      live "/admin/roles/new", RoleFormLive, :new
      live "/admin/roles/:id/edit", RoleFormLive, :edit
      live "/admin/audit", AuditLive, :index
      live "/admin/branding", BrandingLive, :index
    end
  end

  defp load_branding(conn, _), do: assign(conn, :branding, Workspace.Branding.current())

  defp limit_attempts(conn, _) do
    case WorkspaceWeb.RateLimit.hit(
           {conn.remote_ip, conn.request_path},
           :timer.minutes(1),
           15
         ) do
      {:allow, _} ->
        conn

      {:deny, delay} ->
        Logger.warning("Too many attempts", event: "account.rate_limited")

        conn
        |> put_resp_header("retry-after", to_string(ceil(delay / 1000)))
        |> send_resp(429, "Zu viele Versuche. Bitte warte eine Minute.")
        |> halt()
    end
  end
end
