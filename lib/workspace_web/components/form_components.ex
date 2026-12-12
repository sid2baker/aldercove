defmodule WorkspaceWeb.FormComponents do
  @moduledoc "Labelled controls with native form semantics."
  use Phoenix.Component
  import WorkspaceWeb.Icons
  import WorkspaceWeb.CoreComponents
  attr :label, :string, required: true
  attr :name, :string, required: true
  attr :id, :string

  attr :type, :string,
    values: ~w(text email password url search tel number date time select textarea combobox),
    default: "text"

  attr :value, :any, default: nil
  attr :options, :list, default: []
  attr :error, :string, default: nil
  attr :hint, :string, default: nil

  attr :rest, :global,
    include:
      ~w(autocomplete disabled form min max minlength maxlength pattern placeholder readonly required step rows)

  def input(assigns) do
    assigns = assign_new(assigns, :id, fn -> assigns.name end)

    assigns =
      assign(assigns, :attrs, %{
        id: assigns.id,
        name: assigns.name,
        class: "control",
        "aria-invalid": if(assigns.error, do: "true"),
        "aria-describedby": if(assigns.hint || assigns.error, do: "#{assigns.id}-description")
      })

    ~H"""
    <div class="field">
      <label for={@id}>{@label}</label>
      <%= case @type do %>
        <% "select" -> %>
          <select {@attrs} {@rest}>{Phoenix.HTML.Form.options_for_select(@options, @value)}</select>
        <% "textarea" -> %>
          <textarea {@attrs} {@rest}>{@value}</textarea>
        <% _ -> %>
          <input
            {@attrs}
            type={if @type == "combobox", do: "text", else: @type}
            list={if @type == "combobox", do: "#{@id}-options"}
            value={if @type != "password", do: @value}
            {@rest}
          />
          <datalist :if={@type == "combobox"} id={"#{@id}-options"}>
            <option :for={item <- @options} value={item}></option>
          </datalist>
      <% end %>
      <span :if={@hint || @error} id={"#{@id}-description"} class="field-description">
        {@error || @hint}
      </span>
    </div>
    """
  end

  @doc "Read-only value with an accessible copy button. The slot labels the field."
  attr :id, :string, required: true
  attr :value, :string, required: true
  attr :copy_label, :string, required: true
  slot :action
  slot :inner_block, required: true

  def copy_field(assigns) do
    ~H"""
    <div class="field" data-copy-field>
      <div class="copy-label">
        <label for={@id}>{render_slot(@inner_block)}</label>
        <span class="copy-feedback" role="status" aria-atomic="true"></span>
        {render_slot(@action)}
      </div>
      <div class="copy-control">
        <input
          class="control"
          id={@id}
          type="text"
          value={@value}
          readonly
          autocomplete="off"
          spellcheck="false"
        />
        <.icon_button label={@copy_label} aria-controls={@id} data-copy>
          <.icon name={:copy} />
          <.icon name={:check} />
        </.icon_button>
      </div>
    </div>
    """
  end

  attr :type, :string, values: ~w(checkbox radio), default: "checkbox"
  attr :name, :string, required: true
  attr :value, :any, required: true
  attr :checked, :boolean, default: false
  attr :rest, :global, include: ~w(required disabled)
  slot :inner_block, required: true

  def choice(assigns) do
    ~H"""
    <label class="choice">
      <input type={@type} name={@name} value={@value} checked={@checked} {@rest} />
      <span>{render_slot(@inner_block)}</span>
    </label>
    """
  end
end
