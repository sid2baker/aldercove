defmodule Aldercove.Scanning.Page do
  @moduledoc "Decode only known raster formats. Originals are never served inline."
  alias Aldercove.{Scanning, Secrets}
  alias Aldercove.Scanning.{Adjustment, Layout, OCR}
  alias Vix.Vips.{Foreign, Image, Operation}

  @single ~w(VipsForeignLoadPngBuffer VipsForeignLoadJpegBuffer VipsForeignLoadJp2kBuffer VipsForeignLoadJxlBuffer)
  @multiple ~w(VipsForeignLoadTiffBuffer VipsForeignLoadNsgifBuffer VipsForeignLoadWebpBuffer VipsForeignLoadHeifBuffer)

  def preview(id, page, actor) do
    with {:ok, image, pages} <- load(id, page, actor), do: preview_image(image, pages)
  end

  def preview_image(image, pages) do
    with {:ok, preview} <-
           Operation.thumbnail_image(image, 1600, height: 2000, size: :VIPS_SIZE_DOWN),
         {:ok, bytes} <- Image.write_to_buffer(preview, ".jpg[Q=90,strip]") do
      {:ok, bytes, pages}
    end
  end

  def recognize(id, page, rect, actor) do
    with {:ok, image, _} <- load(id, page, actor), do: recognize_image(image, page, rect)
  end

  def recognize_image(image, page, rect) do
    view = Map.get(rect, "view", Adjustment.default())

    with :ok <- Adjustment.check(image, view),
         {:ok, area, origin} <- crop(Adjustment.render(image, view), rect["table_crop"] || rect),
         {rect, candidates} <- selection_layout(area, origin, rect),
         {:ok, words} <-
           Layout.recognize(area, rect["language"] || OCR.default(nil), origin, rect) do
      words = Enum.reject(words, &(String.trim(&1.text) == ""))

      if rect["return_words"] == true and (words != [] or rect["crop"] == true) do
        # The Jido reply contains only portable values. Never persist this working set.
        data =
          Enum.map(words, fn word ->
            %{
              "text" => word.text,
              "bbox" => Tuple.to_list(word.bbox),
              "confidence" => word.confidence,
              "disputed" => word[:disputed],
              "choices" => word[:choices],
              "bounds" => Map.get(word, :bounds),
              "cell" => Map.get(word, :cell)
            }
          end)

        result = %{"words" => data, "origin" => Tuple.to_list(origin)}

        result =
          if rect["crop"] && rect["layout"] do
            Map.put(result, "columns", Layout.columns(area, origin, rect["layout"]))
          else
            result
          end

        {:ok, [if(candidates, do: Map.put(result, "candidates", candidates), else: result)]}
      else
        {:ok, fit_selection(line_items(words, page, origin), rect)}
      end
    end
  end

  defp selection_layout(_area, _origin, %{"single" => true} = rect), do: {rect, nil}
  defp selection_layout(_area, _origin, %{"layout" => _} = rect), do: {rect, nil}

  defp selection_layout(area, origin, rect) do
    candidates = Layout.on_page(area, origin)
    candidates = if Layout.candidates?(candidates), do: candidates, else: Layout.empty()
    {Map.put(rect, "layout", Layout.select(candidates, 50)), candidates}
  end

  # An adjusted box belongs to one item, even if OCR sees several lines.
  defp fit_selection([first | _] = lines, %{"single" => true} = rect) do
    box =
      if rect["snap"] == false do
        [rect["left"], rect["top"], rect["right"] - rect["left"], rect["bottom"] - rect["top"]]
      else
        lines |> Enum.map(& &1["source"]["box"]) |> Enum.reduce(&union/2)
      end

    text = Enum.map_join(lines, "\n", & &1["text"])

    [
      %{
        "text" => text,
        "source" => Map.put(first["source"], "box", box),
        "confidence" => Enum.min(Enum.map(lines, & &1["confidence"])),
        "choices" => if(length(lines) == 1, do: first["choices"]),
        "disputed" => Enum.any?(lines, & &1["disputed"])
      }
    ]
  end

  defp fit_selection(lines, _), do: lines

  defp union([x, y, w, h], [a, b, c, d]) do
    left = min(x, a)
    top = min(y, b)
    [left, top, max(x + w, a + c) - left, max(y + h, b + d) - top]
  end

  def split(text),
    do: text |> String.split(~r/\R/u) |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))

  def crop(image, %{"left" => l, "top" => t, "right" => r, "bottom" => b})
      when is_number(l) and is_number(t) and is_number(r) and is_number(b) and
             l >= 0 and t >= 0 and r <= 1 and b <= 1 and r > l and b > t do
    w = Image.width(image)
    h = Image.height(image)
    x = floor(l * w)
    y = floor(t * h)

    with {:ok, area} <- Operation.extract_area(image, x, y, ceil(r * w) - x, ceil(b * h) - y),
         do: {:ok, area, {x, y, w, h}}
  end

  def crop(_, _), do: {:error, :selection}

  def regroup(%{"words" => words, "origin" => origin}, page, sensitivity) do
    words =
      Enum.map(
        words,
        &%{
          text: &1["text"],
          cell: &1["cell"],
          confidence: &1["confidence"],
          disputed: &1["disputed"],
          choices: &1["choices"],
          bbox: List.to_tuple(&1["bbox"])
        }
      )

    line_items(words, page, List.to_tuple(origin), sensitivity)
  end

  # Image OCR returns words in reading order with crop-relative pixel coordinates.
  @doc false
  def line_items(words, page, {x, y, w, h}, sensitivity \\ 50) do
    words
    |> groups(sensitivity)
    |> Enum.map(fn line ->
      {l, t, r, b} = line |> Enum.map(& &1.bbox) |> Enum.reduce(&enclose/2)

      # Leave room for the selection outline around ascenders and descenders.
      pad = min(b - t, median(Enum.map(line, &height/1))) * 0.16
      left = max(0, x + l - pad)
      top = max(0, y + t - pad)
      right = min(w, x + r + pad)
      bottom = min(h, y + b + pad)

      %{
        "text" => row_text(line),
        "confidence" => Enum.min(Enum.map(line, & &1[:confidence])),
        "choices" => if(length(line) == 1, do: hd(line)[:choices]),
        "disputed" => Enum.any?(line, & &1[:disputed]),
        "source" => %{
          "page" => page,
          "automatic" => true,
          "box" => [left / w, top / h, (right - left) / w, (bottom - top) / h]
        }
      }
    end)
  end

  defp row_text([%{cell: [_, _]} | _] = words) do
    words |> Enum.chunk_by(& &1.cell) |> Enum.map_join(" ", &cell_text/1)
  end

  defp row_text(words), do: join_words(words)

  defp join_words(words), do: Enum.map_join(words, " ", & &1.text)

  # A table row is one item, but each cell can contain several printed lines.
  def cell_text([%{bbox: {_, _, _, _}} | _] = words) do
    words |> text_lines(50) |> Enum.map_join("\n", &join_words/1)
  end

  def cell_text(words), do: join_words(words)

  defp groups([%{cell: [_, _]} | _] = words, level) do
    cond do
      level == 0 -> [words]
      level < 75 -> Enum.chunk_by(words, &hd(&1.cell))
      level < 100 -> Enum.chunk_by(words, & &1.cell)
      true -> Enum.map(words, &[&1])
    end
  end

  defp groups(words, sensitivity), do: text_lines(words, sensitivity)

  defp text_lines(words, sensitivity) do
    words
    |> Enum.reduce([], &append_word(&1, &2, sensitivity))
    |> Enum.reverse()
    |> Enum.map(&Enum.reverse/1)
  end

  defp append_word(word, [], _), do: [[word]]
  defp append_word(word, lines, 100), do: [[word] | lines]

  # Below the midpoint, allow neighboring lines to form a block.
  defp append_word(word, [[previous | _] = line | rest] = lines, level) when level < 50 do
    distance = center_y(word) - center_y(previous)
    limit = max(height(previous), height(word)) * (0.7 + (50 - level) / 10)
    if level > 0 and distance > limit, do: [[word] | lines], else: [[word | line] | rest]
  end

  defp append_word(word, [[previous | _] = line | rest] = lines, level) do
    # Compare against typical words, so one tall box cannot pull the next line in.
    height = median(Enum.map(line, &height/1))
    center = center_y(word)
    lower = center - median(Enum.map(line, &center_y/1)) > (0.7 - (level - 50) / 125) * height
    reset = left(previous) - left(word) > 2 * height and center > center_y(previous)

    # Above the midpoint, split increasingly small horizontal gaps, starting with columns.
    gap = left(word) - elem(previous.bbox, 2)
    separate = level > 50 and gap > height * (100 - level) / (level - 50)

    if lower or reset or separate, do: [[word] | lines], else: [[word | line] | rest]
  end

  defp left(%{bbox: {x, _, _, _}}), do: x
  defp height(%{bbox: {_, top, _, bottom}}), do: bottom - top
  defp center_y(%{bbox: {_, top, _, bottom}}), do: (top + bottom) / 2

  defp median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    (Enum.at(sorted, div(n - 1, 2)) + Enum.at(sorted, div(n, 2))) / 2
  end

  defp enclose({l, t, r, b}, {left, top, right, bottom}),
    do: {min(l, left), min(t, top), max(r, right), max(b, bottom)}

  def load(id, page, actor) when is_integer(page) and page in 1..10000 do
    with {:ok, doc} when not is_nil(doc) <- Scanning.fetch(id, actor, :original),
         bytes when is_binary(bytes) <- Secrets.open(doc.original, "scan-original") do
      from_bytes(bytes, page)
    else
      _ -> {:error, :unsupported}
    end
  end

  def load(_, _, _), do: {:error, :page}

  def from_bytes(bytes, page) do
    with {:ok, image, count} <- decode(bytes, page),
         true <-
           Image.width(image) * Image.height(image) <= 40_000_000 and Image.bands(image) in 1..4,
         {:ok, {oriented, _}} <- Operation.autorot(image) do
      {:ok, oriented, count}
    else
      {:error, :timeout} -> {:error, :timeout}
      _ -> {:error, :unsupported}
    end
  rescue
    _ -> {:error, :unreadable}
  end

  defp decode("%PDF-" <> _ = bytes, page) do
    Aldercove.Scanning.PDFCache.fetch(bytes, page, fn -> render_pdf(bytes, page) end)
  end

  defp decode(bytes, page), do: decode_image(bytes, page)

  defp render_pdf(bytes, page) do
    path = Plug.Upload.random_file!("scan")

    try do
      File.chmod!(path, 0o600)
      File.write!(path, bytes)

      with {info, 0} <- System.cmd("timeout", ["10", "pdfinfo", path], env: [{"LC_ALL", "C"}]),
           [_, n] <- Regex.run(~r/^Pages:\s+(\d+)/m, info),
           total = String.to_integer(n),
           true <- page <= total,
           {png, 0} <-
             System.cmd("timeout", [
               "40",
               "pdftoppm",
               "-f",
               to_string(page),
               "-singlefile",
               "-scale-to",
               "3000",
               "-png",
               path
             ]),
           {:ok, image} <- Image.new_from_buffer(png) do
        {:ok, image, total}
      else
        {_, 124} -> {:error, :timeout}
        _ -> {:error, :unsupported}
      end
    after
      File.rm(path)
    end
  end

  defp decode_image(bytes, page) do
    with {:ok, loader} when loader in @single or loader in @multiple <-
           Foreign.find_load_buffer(bytes),
         {:ok, first} <- Image.new_from_buffer(bytes) do
      count =
        case Image.header_value(first, "n-pages") do
          {:ok, n} when is_integer(n) and loader in @multiple -> n
          _ -> 1
        end

      cond do
        page == 1 ->
          {:ok, first, count}

        page <= count ->
          with {:ok, image} <- Image.new_from_buffer(bytes, page: page - 1),
               do: {:ok, image, count}

        true ->
          {:error, :page}
      end
    end
  end
end
