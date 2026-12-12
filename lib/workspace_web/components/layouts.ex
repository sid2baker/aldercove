defmodule WorkspaceWeb.Layouts do
  use WorkspaceWeb, :html

  def logo_path(%{has_logo: true, version: version}), do: ~p"/branding/logo.png?v=#{version}"
  def logo_path(%{has_logo: false}), do: ~p"/images/workspace.png"

  attr :branding, :map, required: true

  defp brand(assigns) do
    ~H"""
    <div class="brand">
      <img src={logo_path(@branding)} alt="" width="30" height="30" />
      <span>{@branding.name}</span>
    </div>
    """
  end

  embed_templates "layouts/*"
end
