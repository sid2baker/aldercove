defmodule Aldercove.Web.ScanController do
  use Phoenix.Controller, formats: [:json]
  alias Aldercove.Scanning
  alias Aldercove.Scanning.Scanner

  @limit 20 * 1024 * 1024
  @multipart Plug.Parsers.init(parsers: [:multipart], length: @limit + 8192)

  def upload(conn, _) do
    with ["Bearer " <> token] <- get_req_header(conn, "authorization"),
         true <- Scanner.match?({:scanner, token}, nil, []) do
      case file(conn) do
        {:ok, name, bytes} when byte_size(bytes) <= @limit ->
          case Scanning.receive_file(name, bytes, {:scanner, token}) do
            {:ok, id} -> conn |> put_status(201) |> json(%{id: id})
            _ -> send_resp(conn, 422, "")
          end

        :invalid ->
          send_resp(conn, 400, "")

        _ ->
          send_resp(conn, 413, "")
      end
    else
      _ -> send_resp(conn, 401, "")
    end
  rescue
    Plug.Parsers.RequestTooLargeError -> send_resp(conn, 413, "")
    Plug.Parsers.ParseError -> send_resp(conn, 400, "")
  end

  defp file(conn) do
    case get_req_header(conn, "content-type") do
      ["multipart/form-data" <> _] ->
        case Plug.Parsers.call(conn, @multipart).body_params do
          %{"file" => %Plug.Upload{filename: name, path: path}} -> {:ok, name, File.read!(path)}
          _ -> :invalid
        end

      _ ->
        case read_body(conn, length: @limit) do
          {:ok, bytes, _} ->
            name = List.first(get_req_header(conn, "x-filename")) || "scan"
            {:ok, name, bytes}

          {:more, _, _} ->
            :oversize

          _ ->
            :invalid
        end
    end
  end
end
