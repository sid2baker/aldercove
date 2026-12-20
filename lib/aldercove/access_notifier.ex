defmodule Aldercove.AccessNotifier do
  use Ash.Notifier

  @impl true
  def notify(_), do: Phoenix.PubSub.broadcast(Aldercove.PubSub, "access", :check)
end
