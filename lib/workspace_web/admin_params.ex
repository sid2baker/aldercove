defmodule WorkspaceWeb.AdminParams do
  @moduledoc "Parse identifiers and edit versions from administrative forms."
  import Phoenix.LiveView

  def id(value) when is_binary(value) and byte_size(value) <= 19 do
    case Integer.parse(value) do
      {id, ""} when id in 1..9_223_372_036_854_775_807 -> {:ok, id}
      _ -> {:error, :invalid_id}
    end
  end

  def id(_), do: {:error, :invalid_id}

  def target(params) do
    with {:ok, id} <- id(params["target_id"]),
         {:ok, version} <- id(params["version"]),
         do: {:ok, id, version}
  end

  def error(socket, {:error, reason}, path) do
    message =
      case reason do
        :forbidden -> "Kein Zugriff."
        :invalid_id -> "Ungültige Eingabe."
        :not_found -> "Eintrag nicht mehr vorhanden."
        :in_use -> "Die Rolle ist noch zugewiesen."
        _ -> "Der Eintrag hat sich geändert. Bitte prüfe den aktuellen Stand."
      end

    socket |> put_flash(:error, message) |> push_navigate(to: path)
  end
end
