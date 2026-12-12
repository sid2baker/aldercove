defmodule WorkspaceWeb.AssignmentLive do
  use WorkspaceWeb, :live_view
  import WorkspaceWeb.RoleComponents
  alias Workspace.Roles
  alias WorkspaceWeb.AdminParams

  @impl true
  def handle_params(params, _, socket) do
    with {:ok, id} <- AdminParams.id(params["id"]),
         {:ok, assignment} <- Roles.assignment(socket.assigns.current_user, id) do
      versions = Enum.map_join(assignment.roles, ",", &"#{&1.id}.#{&1.version}")
      draft = "assignment-#{id}-#{assignment.version}-#{versions}"

      {:noreply,
       assign(socket,
         page_title: "Rollen zuweisen",
         assignment: assignment,
         draft: draft,
         form: to_form(%{})
       )}
    else
      error -> {:noreply, AdminParams.error(socket, error, ~p"/admin/users")}
    end
  end

  @impl true
  def handle_event("save", params, socket) do
    %{assignment: assignment, current_user: actor} = socket.assigns

    with {:ok, roles} <- selected_roles(params["roles"] || [], assignment.roles),
         {:ok, base} <- base_role(params["base_role"]),
         {:ok, :assigned} <- Roles.assign(actor, assignment.id, assignment.version, roles, base) do
      {:noreply,
       socket
       |> push_event("discard", %{key: socket.assigns.draft})
       |> put_flash(:info, "Zuweisung gespeichert.")
       |> push_navigate(to: ~p"/admin/users")}
    else
      error -> {:noreply, AdminParams.error(socket, error, ~p"/admin/users")}
    end
  end

  defp base_role(nil), do: {:ok, nil}
  defp base_role("admin"), do: {:ok, :admin}
  defp base_role("member"), do: {:ok, :member}
  defp base_role(_), do: {:error, :invalid_id}

  defp selected_roles(values, choices) when is_list(values) do
    by_id = Map.new(choices, &{to_string(&1.id), &1})

    Enum.reduce_while(values, {:ok, []}, fn value, {:ok, roles} ->
      case Map.fetch(by_id, value) do
        {:ok, role} -> {:cont, {:ok, [role | roles]}}
        :error -> {:halt, {:error, :stale}}
      end
    end)
  end

  defp selected_roles(_, _), do: {:error, :invalid_id}
end
