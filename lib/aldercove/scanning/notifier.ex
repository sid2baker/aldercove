defmodule Aldercove.Scanning.Notifier do
  use Ash.Notifier

  @impl true
  def notify(%{action: %{name: action}}) when action in [:receive, :save_review] do
    Phoenix.PubSub.broadcast(Aldercove.PubSub, "scans", :scans_changed)
  end

  def notify(_), do: :ok
end
