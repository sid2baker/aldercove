defmodule WorkspaceWeb.ConnCase do
  @moduledoc "Web tests with an isolated database and a fresh connection."
  use ExUnit.CaseTemplate

  using do
    quote do
      @endpoint WorkspaceWeb.Endpoint
      use WorkspaceWeb, :verified_routes
      import Plug.Conn
      import Phoenix.ConnTest
      import Phoenix.LiveViewTest
    end
  end

  setup tags do
    Workspace.DataCase.setup_sandbox(tags)
    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end
end
