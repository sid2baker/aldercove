defmodule WorkspaceWeb.CoreComponents do
  @moduledoc """
  Shared HEEx components for controllers and LiveViews. Keep domain decisions in callers.
  """
  use Phoenix.Component

  import WorkspaceWeb.Icons

  attr :title, :string, required: true
  attr :width, :atom, values: [:standard, :narrow, :settings], default: :standard
  attr :flash, :map, default: %{}
  slot :actions
  slot :inner_block, required: true

  def page(assigns) do
    ~H"""
    <main class="page" data-width={@width}>
      <div class="page-heading">
        <h1>{@title}</h1>
        {render_slot(@actions)}
      </div>
      <div :if={map_size(@flash) > 0} class="flash">
        <.notice :if={info = Phoenix.Flash.get(@flash, :info)} kind={:success}>{info}</.notice>
        <.notice :if={error = Phoenix.Flash.get(@flash, :error)} kind={:error}>{error}</.notice>
        <.icon_button label="Meldung schließen" data-dismiss phx-click="lv:clear-flash"><.icon name={
          :close
        } /></.icon_button>
      </div>
      {render_slot(@inner_block)}
    </main>
    """
  end

  attr :kind, :atom, values: [:info, :success, :error], default: :info
  slot :inner_block, required: true

  def notice(assigns) do
    ~H"""
    <div class="notice" data-kind={@kind} role={%{error: "alert", success: "status"}[@kind]}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr :kind, :atom, values: [:success, :info, :warning], required: true
  attr :rest, :global
  slot :inner_block, required: true

  def status(assigns) do
    ~H"""
    <span class="status" data-kind={@kind} {@rest}>{render_slot(@inner_block)}</span>
    """
  end

  attr :type, :string, values: ~w(button submit reset), default: "button"
  attr :variant, :atom, values: [:primary, :secondary, :text, :danger], default: :primary
  attr :rest, :global, include: ~w(disabled form name value)
  slot :inner_block, required: true

  def button(assigns) do
    ~H"""
    <button type={@type} class="button" data-variant={@variant} {@rest}>
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :label, :string, required: true
  attr :rest, :global, include: ~w(disabled)
  slot :inner_block, required: true

  def icon_button(assigns) do
    ~H"""
    <button type="button" class="icon-button" aria-label={@label} title={@label} {@rest}>
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :label, :string, required: true
  attr :title, :string, default: "Aktionen"
  slot :inner_block, required: true

  def dropdown(assigns) do
    ~H"""
    <details class="dropdown">
      <summary aria-label={@label}>{@title} <.icon name={:down} /></summary>
      <div class="menu">{render_slot(@inner_block)}</div>
    </details>
    """
  end

  attr :id, :string, required: true
  attr :text, :string, required: true

  def tooltip(assigns) do
    ~H"""
    <span class="tooltip">
      <.icon_button aria-describedby={@id} label="Hinweis"><.icon name={:help} /></.icon_button>
      <span role="tooltip" id={@id}>{@text}</span>
    </span>
    """
  end

  def confirmation_dialog(assigns) do
    ~H"""
    <dialog id="confirmation" aria-labelledby="confirm-title" aria-describedby="confirm-message">
      <h2 id="confirm-title">Aktion bestätigen</h2>
      <p id="confirm-message"></p>
      <form method="dialog" class="actions">
        <.button variant={:secondary} type="submit" value="cancel" autofocus>Abbrechen</.button>
        <.button variant={:danger} type="submit" value="confirm">Bestätigen</.button>
      </form>
    </dialog>
    """
  end
end
