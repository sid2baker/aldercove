defmodule WorkspaceWeb.AuditLive do
  use WorkspaceWeb, :live_view
  alias Workspace.{Audit, Changes}
  alias WorkspaceWeb.AdminParams

  @events %{
    "admin.setup_issued" => {"Einrichtungslink erstellt", "Konto"},
    "admin.reset_issued" => {"Admin-Code erstellt", "Konto"},
    "account.setup" => {"Admin eingerichtet", "Konto"},
    "account.reset" => {"Admin-Passwort geändert", "Konto"},
    "account.register" => {"Konto registriert", "Konto"},
    "account.recover" => {"Passwort zurückgesetzt", "Konto"},
    "account.email_changed" => {"E-Mail-Adresse geändert", "Konto"},
    "account.password_changed" => {"Passwort geändert", "Konto"},
    "account.avatar_changed" => {"Profilbild geändert", "Konto"},
    "branding.updated" => {"Erscheinungsbild geändert", "Organisation"},
    "invitation.issued" => {"Einladung erstellt", "Konto"},
    "invitation.renewed" => {"Einladung erneuert", "Konto"},
    "invitation.revoked" => {"Einladung zurückgezogen", "Konto"},
    "user.disabled" => {"Konto deaktiviert", "Konto"},
    "user.enabled" => {"Konto aktiviert", "Konto"},
    "user.roles" => {"Zuweisung geändert", "Konto"},
    "recovery.issued" => {"Passwortlink erstellt", "Konto"},
    "role.created" => {"Rolle erstellt", "Rolle"},
    "role.updated" => {"Rolle geändert", "Rolle"},
    "role.deleted" => {"Rolle gelöscht", "Rolle"}
  }
  @labels Map.new(@events, fn {key, {label, _}} -> {key, label} end)
  @subjects Map.new(@events, fn {key, {_, subject}} -> {key, subject} end)

  @impl true
  def mount(_, _, socket) do
    if connected?(socket), do: Changes.subscribe(:audit)
    {:ok, assign(socket, :page_title, "Protokoll")}
  end

  @impl true
  def handle_params(params, _, socket) do
    filter = params["event"] || ""

    with {:ok, page} <- AdminParams.id(params["page"] || "1"),
         true <- valid_filter?(filter) do
      {:noreply, load(socket, page, filter)}
    else
      _ -> {:noreply, push_navigate(socket, to: ~p"/admin/audit", replace: true)}
    end
  end

  @impl true
  def handle_event("filter", %{"event" => filter}, socket)
      when filter == socket.assigns.filter and socket.assigns.history.page == 1 do
    {:noreply, socket}
  end

  def handle_event("filter", %{"event" => filter}, socket) do
    path =
      if filter != "" and valid_filter?(filter),
        do: ~p"/admin/audit?event=#{filter}",
        else: ~p"/admin/audit"

    {:noreply, push_patch(socket, to: path)}
  end

  @impl true
  def handle_info(:administration_changed, socket) do
    {:noreply, load(socket, socket.assigns.history.page, socket.assigns.filter)}
  end

  defp valid_filter?(filter), do: filter == "" or Map.has_key?(labels(), filter)

  defp load(socket, page, filter) do
    {:ok, history} = Audit.list(socket.assigns.current_user, page, filter)

    socket
    |> assign(
      history: Map.delete(history, :rows),
      filter: filter,
      form: to_form(%{"event" => filter})
    )
    |> stream(:events, history.rows, reset: true)
  end

  defp labels, do: @labels
  defp subject(action), do: Map.get(@subjects, action, "Eintrag")

  defp field_name("name"), do: "Name"
  defp field_name("description"), do: "Beschreibung"
  defp field_name("logo"), do: "Logo"

  defp changes(values),
    do:
      Enum.map_join(values, ", ", fn
        id when is_integer(id) -> "Rolle ##{id}"
        key -> key
      end)
end
