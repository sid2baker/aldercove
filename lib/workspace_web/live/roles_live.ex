defmodule WorkspaceWeb.RolesLive do
  use WorkspaceWeb, :live_view
  import WorkspaceWeb.RoleComponents
  alias Workspace.{Access, Changes, Roles}
  alias WorkspaceWeb.AdminParams

  @impl true
  def mount(_, _, socket) do
    if connected?(socket), do: Changes.subscribe(:roles)
    {:ok, socket |> assign(:page_title, "Rollen") |> load()}
  end

  @impl true
  def handle_params(params, _, socket),
    do: {:noreply, assign(socket, :table, table_state(params))}

  @impl true
  def handle_event("delete", params, socket) do
    with {:ok, id, version} <- AdminParams.target(params),
         {:ok, :deleted} <- Roles.delete(socket.assigns.current_user, id, version) do
      {:noreply, socket |> put_flash(:info, "Rolle gelöscht.") |> load()}
    else
      error -> {:noreply, AdminParams.error(socket, error, ~p"/admin/roles")}
    end
  end

  @impl true
  def handle_info(:administration_changed, socket), do: {:noreply, load(socket)}

  defp load(socket) do
    actor = socket.assigns.current_user
    {:ok, roles} = Roles.list(actor)
    {:ok, base_roles} = Roles.base_roles(actor)

    socket
    |> assign(
      base_roles: base_roles,
      total: length(roles),
      can_manage: Access.allowed?(actor, {:roles, :manage})
    )
    |> stream(:roles, roles, reset: true)
  end
end
