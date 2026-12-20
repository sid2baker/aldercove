defmodule Aldercove.Web.LiveAuth do
  @moduledoc "Authenticate workspace views and recheck open sessions for revocation."
  import Phoenix.Component, only: [assign: 2]
  import Phoenix.LiveView
  alias Aldercove.Identity

  def on_mount(:default, _, session, socket) do
    token = session["token"]

    if connected?(socket) do
      Phoenix.PubSub.subscribe(Aldercove.PubSub, "access")
      :timer.send_interval(15_000, :check)
    end

    case Identity.current(token) do
      {:ok, actor} ->
        Gettext.put_locale(actor.language || session["lang"] || "en")

        socket =
          socket
          |> assign(token: token, actor: actor)
          |> attach_hook(:session, :handle_event, &check/3)
          |> attach_hook(:session, :handle_info, &message/2)
          |> attach_hook(:session, :handle_async, &check/3)
          |> attach_hook(:session, :handle_params, &check/3)

        {:cont, socket}

      _ ->
        {:halt, redirect(socket, to: "/")}
    end
  end

  defp check(_, _, socket), do: check(socket)
  defp check(socket), do: verify(socket, Identity.current(socket.assigns.token))

  defp message({:deleted, _, _}, socket), do: check(socket)
  defp message({:bulk_action, _, _}, socket), do: check(socket)
  defp message({:row_action, _, _}, socket), do: check(socket)

  defp message(:check, socket) do
    {_, socket} = check(socket)
    {:halt, socket}
  end

  defp message(event, socket) when event in [:refresh, :scans_changed], do: check(socket)
  defp message(_, socket), do: {:cont, socket}

  defp verify(socket, {:ok, actor}) when actor == socket.assigns.actor, do: {:cont, socket}
  defp verify(socket, {:ok, _changed}), do: {:halt, redirect(socket, to: "/workspace")}
  defp verify(socket, _), do: {:halt, redirect(socket, to: "/")}
end
