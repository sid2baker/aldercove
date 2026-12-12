defmodule WorkspaceWeb do
  @moduledoc "Shared imports and verified routes for the server-rendered UI."

  def static_paths, do: ~w(app.css activation.js ui.js live.js fonts images robots.txt)

  def router do
    quote do
      use Phoenix.Router, helpers: false

      import Plug.Conn
      import Phoenix.Controller
      import Phoenix.LiveView.Router
    end
  end

  def controller do
    quote do
      use Phoenix.Controller, formats: [:html, :json]

      import Plug.Conn

      unquote(verified_routes())
    end
  end

  def html do
    quote do
      use Phoenix.Component
      unquote(html_helpers())
    end
  end

  def live_view do
    quote do
      use Phoenix.LiveView
      unquote(html_helpers())
    end
  end

  defp html_helpers do
    quote do
      import WorkspaceWeb.CoreComponents
      import WorkspaceWeb.FormComponents
      import WorkspaceWeb.ListComponents
      import WorkspaceWeb.Icons

      unquote(verified_routes())
    end
  end

  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: WorkspaceWeb.Endpoint,
        router: WorkspaceWeb.Router,
        statics: WorkspaceWeb.static_paths()
    end
  end

  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
