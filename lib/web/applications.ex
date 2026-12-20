defmodule Aldercove.Web.Applications do
  use Phoenix.Component
  use Gettext, backend: Aldercove.Web.Gettext

  def available(grants) do
    [
      %{
        slug: "medication",
        permission: "medication.review",
        title: gettext("Medication plan"),
        description:
          gettext("Select medication from scans and PDFs, review entries and print a draft."),
        icon: "M9 5H5v16h14V5h-4 M9 3h6v4H9z M8 12h8 M8 16h5"
      },
      %{
        slug: "settings",
        permission: nil,
        title: gettext("Settings"),
        description: gettext("Manage your profile and workspace preferences."),
        icon:
          "M3 6h4m4 0h10 M3 12h10m4 0h4 M3 18h4m4 0h10 M11 6a2 2 0 1 1-4 0 2 2 0 1 1 4 0 M17 12a2 2 0 1 1-4 0 2 2 0 1 1 4 0 M11 18a2 2 0 1 1-4 0 2 2 0 1 1 4 0"
      }
    ]
    |> Enum.filter(fn app -> is_nil(app.permission) or app.permission in grants end)
  end

  def settings(grants) do
    [
      %{
        slug: "accounts",
        permission: "users.view",
        title: gettext("Accounts"),
        description: gettext("View members and pending invitations."),
        icon:
          "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 M13 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0 M22 21v-2a4 4 0 0 0-3-3.87 M16 3.13a4 4 0 0 1 0 7.75"
      },
      %{
        slug: "roles",
        permission: "roles.view",
        title: gettext("Roles"),
        description: gettext("See which permissions each role grants."),
        icon: "M12 2 3.5 6v6c0 5 5.2 8.5 8.5 10 3.3-1.5 8.5-5 8.5-10V6L12 2Z M8.5 12l2.5 2.5 5-5"
      },
      %{
        slug: "activity",
        permission: "audit.view",
        title: gettext("Activity"),
        description: gettext("Review who made changes and when."),
        icon: "M3 11a9 9 0 1 1 2.4 7 M3 5v6h6 M12 7v5l3 2"
      },
      %{
        slug: "organization",
        permission: "branding.manage",
        title: gettext("Organization"),
        description: gettext("Change the name shown across your workspace."),
        icon:
          "M3 21h18 M5 21V4a1 1 0 0 1 1-1h9a1 1 0 0 1 1 1v17 M16 9h4v12 M9 7h3 M9 11h3 M9 21v-5h3v5"
      },
      %{
        slug: "data",
        permission: ~w(scans.delete medication.delete),
        title: gettext("Data management"),
        description: gettext("Delete scans and medication cases."),
        icon: "M4 6h16M9 6V3h6v3M6 6l1 15h10l1-15M10 10v7m4-7v7"
      },
      %{
        slug: "profile",
        permission: nil,
        title: gettext("My profile"),
        description: gettext("Change your language, email address and password."),
        icon: "M16 7a4 4 0 1 1-8 0 4 4 0 1 1 8 0 M4 21v-2a4 4 0 0 1 4-4h8a4 4 0 0 1 4 4v2"
      }
    ]
    |> Enum.filter(fn
      %{permission: permissions} when is_list(permissions) ->
        Enum.any?(permissions, &(&1 in grants))

      app ->
        is_nil(app.permission) or app.permission in grants
    end)
  end

  def bar(assigns) do
    ~H"""
    <header class="workspace-bar">
      <.link navigate="/workspace" class="brand">
        <img src="/mark.svg" width="36" height="36" alt=""/>
        {@name}
      </.link>
      <span>{Aldercove.Web.TableCells.label(@actor.kind)}</span>
      <.form for={%{}} action="/logout" method="post"><button>{gettext("Sign out")}</button></.form>
    </header>
    """
  end

  def launcher(assigns) do
    ~H"""
    <h1 :if={!@settings}>{gettext("Applications")}</h1>
    <nav class="apps" aria-label={if @settings,do: gettext("Settings"),else: gettext("Applications")}>
      <.link :for={app <- @apps} id={"app-#{app.slug}"} navigate={if app.slug == "medication", do: "/workspace/" <> app.slug} patch={if app.slug != "medication", do: @prefix <> app.slug}>
        <svg class="app-icon" viewBox="0 0 24 24" aria-hidden="true"><path d={app.icon}/></svg>
        <svg class="arrow" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12h14m-6-6 6 6-6 6"/></svg>
        <strong>{app.title}</strong>
        <span>{app.description}</span>
      </.link>
    </nav>
    """
  end
end
