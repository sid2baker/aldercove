defmodule WorkspaceWeb.RoleFormLive do
  use WorkspaceWeb, :live_view
  alias Workspace.{Access, Roles, Roles.Role}
  alias WorkspaceWeb.{AdminParams, Modules}

  @impl true
  def handle_params(params, _, socket) do
    actor = socket.assigns.current_user

    with {:ok, role} <- fetch(socket.assigns.live_action, params, actor),
         true <- Access.includes?(actor, role.permissions) do
      {:noreply,
       assign(socket,
         page_title: if(role.id, do: "Rolle bearbeiten", else: "Neue Rolle"),
         role: role,
         form: to_form(Ecto.Changeset.change(role)),
         draft: "role-#{role.id || "new"}-#{role.version}",
         groups: Modules.permission_groups(Access.grants(actor))
       )}
    else
      false -> {:noreply, AdminParams.error(socket, {:error, :forbidden}, ~p"/admin/roles")}
      error -> {:noreply, AdminParams.error(socket, error, ~p"/admin/roles")}
    end
  end

  defp fetch(:new, _, _), do: {:ok, %Role{}}

  defp fetch(:edit, params, actor) do
    with {:ok, id} <- AdminParams.id(params["id"]), do: Roles.get(actor, id)
  end

  @impl true
  def handle_event("save", params, socket) do
    %{role: role, current_user: actor} = socket.assigns
    attrs = params |> Map.take(~w(name description permissions)) |> Map.put_new("permissions", [])

    result =
      if role.id,
        do: Roles.update(actor, role.id, role.version, attrs),
        else: Roles.create(actor, attrs)

    case result do
      {:ok, _} ->
        {:noreply,
         socket
         |> push_event("discard", %{key: socket.assigns.draft})
         |> put_flash(:info, "Rolle gespeichert.")
         |> push_navigate(to: ~p"/admin/roles")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply,
         socket |> put_flash(:error, message(changeset)) |> assign(:form, to_form(changeset))}

      error ->
        {:noreply, AdminParams.error(socket, error, ~p"/admin/roles")}
    end
  end

  defp message(changeset) do
    cond do
      error_option(changeset, :permissions, :validation) == :grants ->
        "Wähle auch das Leserecht für das Modul. Zuweisungen brauchen zusätzlich Zugriff auf die Nutzerliste."

      error_option(changeset, :permissions, :validation) == :required ->
        "Wähle mindestens ein Recht."

      error_option(changeset, :name, :constraint) == :unique or
          error_option(changeset, :name_key, :validation) == :exclusion ->
        "Dieser Rollenname ist vergeben."

      true ->
        "Bitte prüfe Name, Beschreibung und Auswahl."
    end
  end

  defp error_option(changeset, field, option) do
    case changeset.errors[field] do
      {_, options} -> options[option]
      nil -> nil
    end
  end
end
