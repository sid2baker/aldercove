defmodule Aldercove.Web.MedicationController do
  use Phoenix.Controller, formats: [:html]
  alias Aldercove.Medication.Plan
  alias Aldercove.Scanning.{Adjustment, Page}

  def preview_url(id, page, view, crop) do
    url = Adjustment.url("/medication/#{id}/image/#{page}", view)

    if crop do
      url
      |> URI.parse()
      |> URI.append_query(URI.encode_query(%{"crop" => view_box(crop)}))
      |> URI.to_string()
    else
      url
    end
  end

  def view_box(nil), do: "0 0 1 1"
  def view_box(box), do: Enum.join(box, " ")

  defp preview(image, nil), do: {:ok, image}

  defp preview(image, value) when is_binary(value) and byte_size(value) <= 128 do
    with [{x, ""}, {y, ""}, {w, ""}, {h, ""}] <- Enum.map(String.split(value), &Float.parse/1),
         true <- Enum.all?([x, y, w, h], &(&1 >= 0 and &1 <= 1.000001)),
         true <- x + w <= 1.000001 and y + h <= 1.000001,
         {:ok, area, _} <-
           Page.crop(image, %{
             "left" => x,
             "top" => y,
             "right" => min(1, x + w),
             "bottom" => min(1, y + h)
           }) do
      {:ok, area}
    else
      _ -> :error
    end
  end

  defp preview(_, _), do: :error

  def image(conn, %{"id" => id, "page" => number}) do
    with {page, ""} <- Integer.parse(number),
         {:ok, view} <- Adjustment.parse(conn.query_params),
         {:ok, image, total} <- Plan.load_page(id, page, get_session(conn, :token)),
         :ok <- Adjustment.check(image, view),
         {:ok, rendered} <- preview(Adjustment.render(image, view), conn.query_params["crop"]),
         {:ok, bytes, _} <- Page.preview_image(rendered, total) do
      aspect = Vix.Vips.Image.width(image) / Vix.Vips.Image.height(image)

      conn
      |> put_resp_header("x-page-aspect", to_string(aspect))
      |> put_resp_header("x-page-count", to_string(total))
      |> put_resp_content_type("image/jpeg", nil)
      |> send_resp(200, bytes)
    else
      _ -> send_resp(conn, 404, "")
    end
  end
end
