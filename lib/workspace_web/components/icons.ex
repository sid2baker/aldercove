defmodule WorkspaceWeb.Icons do
  @moduledoc "Small local outline icons. The enclosing action supplies the label."
  use Phoenix.Component

  @icons %{
    roles: "M12 2l8 3v6c0 5-4 9-8 11-4-2-8-6-8-11V5zM8 12l3 3 5-6",
    history: "M3 11a9 9 0 1 1 2.5 7M3 5v6h6M12 7v5l3 2",
    plus: "M12 4v16M4 12h16",
    down: "m6 9 6 6 6-6",
    help: "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M9 9a3 3 0 1 1 4 2.8c-1 .4-1 1-1 2M12 17v.1",
    search: "M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0M15 15l6 6",
    users:
      "M3 20v-1.6A4.4 4.4 0 0 1 7.4 14h4.2a4.4 4.4 0 0 1 4.4 4.4V20M16 4.5a3.6 3.6 0 0 1 0 6.8M18 14a4.3 4.3 0 0 1 3.5 4.3V20M13 7.5a3.5 3.5 0 1 1-7 0 3.5 3.5 0 1 1 7 0",
    account:
      "M21.2 12a9.2 9.2 0 1 1-18.4 0 9.2 9.2 0 1 1 18.4 0M15 9.5a3 3 0 1 1-6 0 3 3 0 1 1 6 0M5.5 18.5c2-5 11-5 13 0",
    branding: "M3 4h18v16H3zM3 16l5-5 5 5 3-3 5 5M17 8a1.5 1.5 0 1 1-3 0 1.5 1.5 0 1 1 3 0",
    upload: "M4 15v4a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-4M12 15V3m-5 5 5-5 5 5",
    menu: "M4 6h16M4 12h16M4 18h16",
    logout: "M10 4H5a1 1 0 0 0-1 1v14a1 1 0 0 0 1 1h5M9 12h12m-5-5 5 5-5 5",
    invite:
      "M2 20v-1.6A4.4 4.4 0 0 1 6.4 14h4.2a4.4 4.4 0 0 1 4.4 4.4V20M15 10h7m-3.5-3.5v7M12 7.5a3.5 3.5 0 1 1-7 0 3.5 3.5 0 1 1 7 0",
    renew: "M20.5 11a8.6 8.6 0 1 1-3.2-5.8l3.2 3.3M15 8.5h5.5V3",
    close: "M6 6l12 12M6 18 18 6",
    success: "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M8 12l3 3 5-6",
    copy:
      "M10 8h9a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-9a2 2 0 0 1-2-2v-9a2 2 0 0 1 2-2M15 5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2",
    check: "m5 12 4 4L19 6"
  }

  attr :name, :atom, values: Map.keys(@icons), required: true

  def icon(assigns) do
    assigns = assign(assigns, :path, Map.fetch!(@icons, assigns.name))

    ~H"""
    <svg
      class="icon"
      data-icon={@name}
      width="16"
      height="16"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="1.75"
      stroke-linecap="round"
      stroke-linejoin="round"
      aria-hidden="true"
    >
      <path d={@path} />
    </svg>
    """
  end
end
