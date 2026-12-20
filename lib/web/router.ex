defmodule Aldercove.Web.Router do
  use Phoenix.Router
  import Phoenix.LiveView.Router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:protect_from_forgery)

    plug(:put_secure_browser_headers, %{
      "cache-control" => "no-store",
      "content-security-policy" =>
        "default-src 'self'; img-src 'self' blob:; frame-ancestors 'none'; base-uri 'none'; form-action 'self'"
    })

    plug(:put_root_layout, html: {Aldercove.Web.Layout, :root})
    plug(:language)
  end

  post("/api/scans", Aldercove.Web.ScanController, :upload)

  scope "/", Aldercove.Web do
    pipe_through :browser
    get "/", LoginController, :index
    post("/login", LoginController, :login)
    post("/redeem", LoginController, :redeem)
    post("/profile/language", LoginController, :language)
    post("/profile", LoginController, :profile)
    post("/logout", LoginController, :logout)

    get "/medication/:id/image/:page", MedicationController, :image

    live_session :workspace, on_mount: Aldercove.Web.LiveAuth do
      live("/workspace", WorkspaceLive)
      live("/workspace/medication", MedicationLive)
      live("/workspace/medication/:id", MedicationLive)
      live("/workspace/settings/:section", WorkspaceLive)
      live("/workspace/:app", WorkspaceLive)
    end
  end

  defp language(conn, _) do
    locale =
      case conn.params["lang"] do
        lang when lang in ["de", "en"] -> lang
        _ -> get_session(conn, :lang) || "en"
      end

    locale =
      case Aldercove.Identity.current(get_session(conn, :token)) do
        {:ok, %{language: language}} when not is_nil(language) -> language
        _ -> locale
      end

    Gettext.put_locale(locale)
    put_session(conn, :lang, locale)
  end
end
