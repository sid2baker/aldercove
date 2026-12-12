defmodule WorkspaceWeb.ImageUpload do
  @moduledoc "Share the browser-resized picture upload between profile and branding settings."
  use WorkspaceWeb, :html
  import Phoenix.LiveView
  alias Workspace.Icon

  def allow(socket) do
    allow_upload(socket, :pixels, accept: :any, max_entries: 1, max_file_size: Icon.byte_count())
  end

  def cancel(socket) do
    Enum.reduce(socket.assigns.uploads.pixels.entries, socket, fn entry, acc ->
      cancel_upload(acc, :pixels, entry.ref)
    end)
  end

  def consume(socket, fallback) do
    case uploaded_entries(socket, :pixels) do
      {[], []} ->
        {:ok, fallback}

      {[entry], []} ->
        consume_uploaded_entry(socket, entry, fn %{path: path} ->
          {:ok, File.read(path)}
        end)

      _ ->
        {:error, :invalid_image}
    end
  end

  attr :kind, :atom, values: [:avatar, :logo], required: true
  attr :upload, :any, required: true
  attr :src, :string, required: true
  attr :initials, :string, default: nil
  slot :inner_block

  def picker(assigns) do
    ~H"""
    <div class="picture-picker">
      <.preview id={"#{@kind}-preview"} src={@src} initials={@initials} />
      <div class="picture-title">
        <strong>{if @kind == :logo, do: "Logo", else: "Profilbild"}</strong>
        <span class="description">{if @kind == :logo,
          do: "Kopfzeile und Favicon",
          else: "PNG oder JPG"}</span>
      </div>
      <.live_file_input upload={@upload} hidden aria-label="Bilddaten" />
      <.button variant={if @kind == :logo, do: :text, else: :secondary} data-pick>
        <.icon :if={@kind == :avatar} name={:upload} />
        {cond do
          @kind == :logo -> "Logo ändern"
          @src || @upload.entries != [] -> "Ändern"
          true -> "Hochladen"
        end}
      </.button>
      {render_slot(@inner_block)}
    </div>
    <div id={"#{@kind}-error"} phx-update="ignore" class="picture-error" role="alert"></div>
    <.notice :if={@upload.errors != []} kind={:error}>Bitte wähle ein anderes Bild.</.notice>
    """
  end

  attr :id, :string, required: true
  attr :src, :string, required: true
  attr :initials, :string, default: nil

  def preview(assigns) do
    ~H"""
    <span class="picture">
      <img :if={@src} src={@src} alt="" />
      <span :if={!@src}>{@initials}</span>
      <canvas id={@id} width={Icon.size()} height={Icon.size()} phx-update="ignore" aria-hidden="true"></canvas>
    </span>
    """
  end
end
