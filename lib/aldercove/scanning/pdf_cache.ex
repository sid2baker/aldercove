defmodule Aldercove.Scanning.PDFCache do
  @moduledoc "Keep one rendered PDF page in memory for two minutes of inactivity."
  use GenServer
  @idle 120_000

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  # Called only after Ash authorized the original. Render outside the server so
  # an expensive document cannot block another user's cached page.
  def fetch(bytes, page, render) do
    key = {:crypto.hash(:sha256, bytes), page}

    case GenServer.call(__MODULE__, {:get, key}) do
      nil ->
        with {:ok, _, _} = result <- render.() do
          GenServer.call(__MODULE__, {:put, key, result})
        end

      hit ->
        hit
    end
  end

  @impl true
  def init(nil), do: {:ok, nil}

  @impl true
  def handle_call({:get, key}, _, {key, result} = state), do: {:reply, result, state, @idle}
  def handle_call({:get, _}, _, _), do: {:reply, nil, nil}
  def handle_call({:put, key, result}, _, _), do: {:reply, result, {key, result}, @idle}

  @impl true
  def handle_info(:timeout, _), do: {:noreply, nil, :hibernate}
end
