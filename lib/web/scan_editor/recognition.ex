defmodule Aldercove.Web.ScanEditor.Recognition do
  @moduledoc "Runs one local OCR job at a time and applies its result to the open editor."
  import Phoenix.Component, only: [assign: 2]
  import Phoenix.LiveView, only: [start_async: 3, push_event: 3]
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Medication.{Draft, Recognize}
  alias Aldercove.Scanning.Layout
  alias Aldercove.Web.ScanEditor.Pages

  def scan_all(%{assigns: %{preparing: page}} = socket) when not is_nil(page), do: socket

  def scan_all(socket) do
    pages = Enum.to_list(1..socket.assigns.pages)

    crops =
      Enum.reduce(pages, socket.assigns.crops, fn page, acc ->
        Map.put_new_lazy(acc, page, &Pages.new_crop/0)
      end)

    socket
    |> assign(stage: "scan", crops: crops, scan_queue: pages, scan_errors: %{})
    |> scan_next()
  end

  defp scan_next(%{assigns: %{scan_queue: []}} = socket) do
    socket = assign(socket, scan_queue: nil)
    if socket.assigns.pages == 1, do: socket, else: Pages.activate(socket, 1)
  end

  defp scan_next(%{assigns: %{scan_queue: [page | rest]}} = socket) do
    socket = socket |> Pages.activate(page) |> assign(scan_queue: rest)
    read_crop(socket)
  end

  def read_crop(socket, options \\ %{}) do
    %{crops: crops, page: page} = socket.assigns
    crop = crops[page]

    socket
    |> assign(scan_errors: Map.delete(socket.assigns.scan_errors, page))
    |> recognize(Map.merge(crop.rect, Map.put(options, "return_words", true)), :crop)
  end

  def reread(socket, item, col) do
    with %{"page" => page} <- item["source"],
         [x, y, w, h] <- Draft.result_box(item, col) do
      target = if item["cells"], do: :cell, else: :line

      rect = %{
        "left" => x,
        "top" => y,
        "right" => min(1, x + w),
        "bottom" => min(1, y + h),
        "single" => true,
        "snap" => target == :line
      }

      rect = clip(rect, item["crop"])

      rect =
        if target == :cell && item["crop"],
          do: Map.put(rect, "table_crop", Pages.rect(item["crop"])),
          else: rect

      socket |> Pages.activate(page) |> recognize(rect, target)
    else
      _ -> socket
    end
  end

  defp clip(rect, nil), do: rect

  defp clip(rect, [x, y, w, h]) do
    %{
      rect
      | "left" => max(x, rect["left"]),
        "top" => max(y, rect["top"]),
        "right" => min(x + w, rect["right"]),
        "bottom" => min(y + h, rect["bottom"])
    }
  end

  defp new_layout(candidates) do
    candidates = if Layout.candidates?(candidates), do: candidates, else: Layout.empty()
    %{candidates: candidates, lines: Layout.select(candidates, 50), spacing: 50}
  end

  def page_layout(assigns),
    do: Map.get_lazy(assigns.layouts, assigns.page, fn -> new_layout(Layout.empty()) end)

  defp recognize(socket, rect, target) do
    %{plan: %{id: id}, page: page, token: token} = socket.assigns

    rect =
      case socket.assigns.layouts[page] do
        nil -> rect
        layout -> Map.put(rect, "layout", layout.lines)
      end

    rect =
      Map.merge(rect, %{
        "language" => socket.assigns.ocr_language,
        "view" => Pages.current(socket.assigns),
        "crop" => target == :crop
      })

    socket
    |> assign(busy: true, message: nil)
    |> start_async({:ocr, id, page, target}, fn -> Recognize.recognize(id, page, rect, token) end)
  end

  def handle_async(
        {:ocr, id, page, target},
        result,
        %{assigns: %{plan: %{id: id}, page: page}} = socket
      ) do
    socket = socket |> assign(busy: false) |> finish(target, result) |> continue_scan()
    {:noreply, Pages.prepare_next(socket)}
  end

  def handle_async(_, _, socket), do: {:noreply, socket}

  defp finish(socket, :crop, {:ok, {:ok, [%{"words" => words} = data]}}) do
    %{page: page, layouts: layouts, words_by_page: cache} = socket.assigns

    layouts =
      case data do
        %{"candidates" => candidates} -> Map.put(layouts, page, new_layout(candidates))
        _ -> layouts
      end

    socket = assign(socket, layouts: layouts, words_by_page: Map.put(cache, page, words))
    if words == [], do: no_text(socket), else: replace_crop(socket, data)
  end

  defp finish(socket, target, {:ok, {:ok, [line]}}) when target in [:cell, :line] do
    %{col: col, row: row} = result = socket.assigns.result

    updated =
      case target do
        :cell ->
          Draft.reread_cell(row, col, line)

        :line ->
          line
          |> Map.merge(Map.take(row, ["crop_id", "crop"]))
          |> Pages.with_view(Pages.current(socket.assigns))
      end

    socket
    |> assign(result: %{result | row: updated}, message: nil)
    |> push_event("reading_updated", %{text: line["text"]})
  end

  defp finish(socket, _, {:ok, {:ok, []}}), do: no_text(socket)

  defp finish(socket, _, {:ok, {:error, :timeout}}),
    do:
      assign(socket,
        message: gettext("Reading the page timed out. Try again or upload a smaller scan.")
      )

  defp finish(socket, _, {:ok, {:error, reason}}) when reason in [:busy, :unavailable],
    do:
      assign(socket,
        message: gettext("The scanner is busy or unavailable. Try again in a moment.")
      )

  defp finish(socket, _, _),
    do:
      assign(socket,
        message: gettext("Could not read the selection. Try again or enter the text manually.")
      )

  defp no_text(socket),
    do: assign(socket, message: gettext("No text found. Try a different area."))

  defp replace_crop(socket, data) do
    %{page: page, crops: crops, items: items, scan_queue: queue} = socket.assigns
    crop = crops[page]
    view = Pages.current(socket.assigns)
    previous = Enum.find(items, &(&1["crop_id"] == crop.id))
    scope = if is_nil(queue), do: {:crop, crop.id}, else: :page

    rows =
      Recognize.cropped_rows(data, page, previous, crop.id, Pages.box(crop.rect), view)

    assign(socket,
      stage: "scan",
      message: nil,
      crops: Map.put(crops, page, %{crop | pending: false}),
      items: Draft.replace_rows(items, rows, page, scope)
    )
  end

  defp continue_scan(%{assigns: %{scan_queue: nil}} = socket), do: socket
  defp continue_scan(%{assigns: %{message: nil}} = socket), do: scan_next(socket)

  defp continue_scan(socket) do
    %{page: page, scan_errors: errors, message: message} = socket.assigns
    warning = message <> " " <> gettext("Previous entries on this page were kept.")
    socket |> assign(scan_errors: Map.put(errors, page, warning), message: nil) |> scan_next()
  end
end
