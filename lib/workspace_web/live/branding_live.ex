defmodule WorkspaceWeb.BrandingLive do
  use WorkspaceWeb, :live_view
  alias Workspace.Branding
  alias WorkspaceWeb.{ImageUpload, Layouts}

  @impl true
  def mount(_, _, socket) do
    {:ok, socket |> assign(:page_title, "Erscheinungsbild") |> ImageUpload.allow() |> reset()}
  end

  defp reset(socket) do
    brand = socket.assigns.branding
    assign(socket, source: brand, form: to_form(%{"name" => brand.name}), remove: false)
  end

  @impl true
  def handle_event("validate", params, socket) do
    remove = socket.assigns.remove and socket.assigns.uploads.pixels.entries == []
    {:noreply, assign(socket, form: to_form(Map.take(params, ["name"])), remove: remove)}
  end

  def handle_event("remove", _, socket) do
    {:noreply, socket |> ImageUpload.cancel() |> assign(:remove, true)}
  end

  def handle_event("cancel", _, socket) do
    {:noreply, socket |> ImageUpload.cancel() |> clear_flash() |> reset()}
  end

  def handle_event("save", params, socket) do
    %{current_user: actor, source: source, remove: remove} = socket.assigns

    with {:ok, image} <- ImageUpload.consume(socket, if(remove, do: :remove, else: :keep)),
         {:ok, _} <- Branding.update(actor, source.version, params["name"], image) do
      {:noreply,
       socket
       |> assign(:branding, Branding.current())
       |> reset()
       |> put_flash(:info, "Erscheinungsbild gespeichert.")}
    else
      {:error, :stale} ->
        {:noreply, assign(socket, :branding, Branding.current())}

      {:error, :invalid_name} ->
        {:noreply, put_flash(socket, :error, "Gib einen Anzeigenamen mit 1 bis 80 Zeichen ein.")}

      {:error, :forbidden} ->
        {:noreply, redirect(socket, to: ~p"/")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Bitte wähle das Bild erneut aus.")}
    end
  end

  defp logo(_, true), do: ~p"/images/workspace.png"
  defp logo(source, false), do: Layouts.logo_path(source)
end
