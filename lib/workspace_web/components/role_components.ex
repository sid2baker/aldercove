defmodule WorkspaceWeb.RoleComponents do
  use WorkspaceWeb, :html
  alias WorkspaceWeb.Modules

  def base_name(role) when role in [:admin, "admin"], do: "Admin"
  def base_name(role) when role in [:member, "member"], do: "Mitglied"

  def base_description(:admin), do: "Alle aktuellen und künftigen Modulrechte"
  def base_description(:member), do: "Eigenes Profil verwalten · Standard für Einladungen"

  attr :permissions, :list, required: true

  def grants(assigns) do
    ~H"""
    <details class="grants">
      <summary>
        {length(@permissions)} {if length(@permissions) == 1,
          do: "Recht",
          else: "Rechte"}
      </summary>
      <div :for={group <- Modules.permission_groups(@permissions)}>
        <strong>{group.title}</strong>
        {Enum.map_join(group.rights, ", ", & &1.label)}
      </div>
    </details>
    """
  end
end
