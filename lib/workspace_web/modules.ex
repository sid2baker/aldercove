defmodule WorkspaceWeb.Modules do
  @moduledoc "Navigation and role editor labels for the actions defined in Access."
  use WorkspaceWeb, :verified_routes

  alias Workspace.Access

  # Both the initial HTTP request and live navigation use this policy.
  def permission(WorkspaceWeb.AccountLive, :index), do: {:account, :view}
  def permission(WorkspaceWeb.UsersLive, :index), do: {:users, :view}
  def permission(WorkspaceWeb.AssignmentLive, :edit), do: {:roles, :assign}
  def permission(WorkspaceWeb.RolesLive, :index), do: {:roles, :view}

  def permission(WorkspaceWeb.RoleFormLive, action) when action in [:new, :edit],
    do: {:roles, :manage}

  def permission(WorkspaceWeb.AuditLive, :index), do: {:audit, :view}
  def permission(WorkspaceWeb.BrandingLive, :index), do: {:branding, :manage}
  def permission(_, _), do: nil

  # The first visible module is the landing page.
  defp all do
    [
      %{id: :users, title: "Nutzer", icon: :users, path: ~p"/admin/users"},
      %{id: :roles, title: "Rollen", icon: :roles, path: ~p"/admin/roles"},
      %{id: :audit, title: "Protokoll", icon: :history, path: ~p"/admin/audit"},
      %{id: :branding, title: "Erscheinungsbild", icon: :branding, path: ~p"/admin/branding"},
      %{id: :account, title: "Mein Profil", icon: :account, path: ~p"/account"}
    ]
  end

  def visible_to(actor), do: Enum.filter(all(), &Access.allowed?(actor, {&1.id, :view}))

  def permission_groups(grants) do
    catalog = Access.catalog()

    for item <- all(),
        Keyword.has_key?(catalog, item.id),
        Access.key({item.id, :view}) in grants do
      rights =
        for action <- catalog[item.id],
            permission = {item.id, action},
            key = Access.key(permission),
            key in grants do
          %{key: key, label: label(permission), requires: Access.prerequisites(permission)}
        end

      %{title: item.title, rights: rights}
    end
  end

  defp label({_, :view}), do: "Ansehen"
  defp label({:users, :invite}), do: "Einladen und erneuern"
  defp label({:users, :revoke}), do: "Einladungen zurückziehen"
  defp label({:users, :disable}), do: "Konten deaktivieren und aktivieren"
  defp label({:users, :reset}), do: "Passwortlinks erstellen"
  defp label({:roles, :manage}), do: "Erstellen, bearbeiten und löschen"
  defp label({:roles, :assign}), do: "Zuweisen"
end
