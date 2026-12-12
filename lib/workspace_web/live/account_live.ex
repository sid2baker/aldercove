defmodule WorkspaceWeb.AccountLive do
  use WorkspaceWeb, :live_view
  alias Workspace.{Access, Accounts.Avatar}
  alias WorkspaceWeb.{ImageUpload, RoleComponents}

  @impl true
  def mount(_, _, socket) do
    {:ok, socket |> assign(page_title: "Mein Profil", form: to_form(%{})) |> ImageUpload.allow()}
  end

  @impl true
  def handle_event("validate", _, socket) do
    {:noreply, assign(socket, :avatar_version, socket.assigns.current_user.version)}
  end

  def handle_event("cancel", _, socket), do: {:noreply, ImageUpload.cancel(socket)}

  def handle_event("remove", params, socket) do
    if params["version"] == to_string(socket.assigns.current_user.version),
      do: save(socket, :remove),
      else: stale(socket)
  end

  def handle_event("save", _, socket) do
    with true <- socket.assigns[:avatar_version] == socket.assigns.current_user.version,
         {:ok, pixels} <- ImageUpload.consume(socket, nil) do
      save(socket, pixels)
    else
      false -> stale(socket)
      {:error, _} -> {:noreply, put_flash(socket, :error, "Bitte wähle das Bild erneut aus.")}
    end
  end

  defp stale(socket) do
    {:noreply,
     socket
     |> ImageUpload.cancel()
     |> put_flash(:error, "Dein Profil wurde geändert. Bitte versuche es erneut.")}
  end

  defp save(socket, image) do
    case Avatar.update(socket.assigns.current_user, image) do
      {:ok, _} ->
        message = if image == :remove, do: "Profilbild entfernt.", else: "Profilbild gespeichert."
        {:noreply, put_flash(socket, :info, message)}

      {:error, :stale} ->
        stale(socket)

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Das Profilbild konnte nicht gespeichert werden.")}
    end
  end

  defp avatar(%{has_avatar: true, version: version}), do: ~p"/account/avatar.png?v=#{version}"
  defp avatar(_), do: nil

  defp initials(email) do
    email
    |> String.split("@", parts: 2)
    |> List.first()
    |> String.split(~r/[._+-]+/, trim: true)
    |> Enum.take(2)
    |> Enum.map_join(&String.first/1)
    |> String.upcase()
  end

  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :action, :string, required: true
  attr :form, :any, required: true
  slot :inner_block, required: true

  defp credential_dialog(assigns) do
    ~H"""
    <dialog id={@id} aria-labelledby={"#{@id}-title"} phx-update="ignore">
      <h2 id={"#{@id}-title"}>{@title}</h2>
      <.form for={@form} id={"#{@id}-form"} action={@action} method="post" class="form-stack">
        {render_slot(@inner_block)}
        <.input
          type="password"
          id={"#{@id}-current"}
          name="current_password"
          label="Aktuelles Passwort"
          autocomplete="current-password"
          required
        />
        <span class="muted">Andere Sitzungen werden beendet.</span>
        <div class="actions">
          <.button variant={:text} data-close>Abbrechen</.button>
          <.button type="submit">Speichern</.button>
        </div>
      </.form>
    </dialog>
    """
  end
end
