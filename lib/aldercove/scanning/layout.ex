defmodule Aldercove.Scanning.Layout do
  @moduledoc "Page-relative separators shared by the preview and cell OCR."
  alias Aldercove.Scanning.{Grid, OCR}
  alias Vix.Vips.{Image, Operation}

  @empty %{"rows" => [], "columns" => []}
  def empty, do: @empty

  # Each candidate stores a position and the sensitivity at which it appears.
  def detect(image) do
    sample = Operation.thumbnail_image!(image, 1800, height: 2200, size: :VIPS_SIZE_DOWN)
    {_, rows, cols} = Grid.profiles(sample)

    case Grid.rules(rows, cols) do
      {ys, xs} -> %{"rows" => rules(ys, length(rows)), "columns" => rules(xs, length(cols))}
      nil -> whitespace(rows, cols)
    end
  end

  defp rules(bands, n), do: for({i, size} <- bands, do: [Float.round((i + size / 2) / n, 6), 0])

  defp whitespace(rows, cols) do
    # Ignore isolated specks. Estimate text height from typical runs of ink.
    runs = rows |> runs(0.012) |> merge_specks()
    {height, count} = text_height(runs)

    if count >= 3 do
      xs = gaps(runs(cols, 0.005), length(cols), height * 1.5)
      ys = gaps(runs, length(rows), height * 0.8)

      if xs != [] and ys != [] and length(xs) <= 12 and length(ys) <= 80,
        do: %{"rows" => ys, "columns" => xs},
        else: @empty
    else
      @empty
    end
  end

  # Bridge isolated scan noise only in the projection. OCR still sees the original ink.
  defp merge_specks([{true, i, a}, {false, _, mark}, {true, _, b} | rest]) when mark <= 2 do
    merge_specks([{true, i, a + mark + b} | rest])
  end

  defp merge_specks([run | rest]), do: [run | merge_specks(rest)]
  defp merge_specks([]), do: []

  defp runs(profile, threshold) do
    profile
    |> Enum.with_index()
    |> Enum.chunk_by(fn {ink, _} -> ink <= threshold end)
    |> Enum.map(fn [{ink, start} | _] = run -> {ink <= threshold, start, length(run)} end)
  end

  defp text_height(runs) do
    heights = for {false, _, size} <- runs, size >= 4, do: size
    {Enum.at(Enum.sort(heights), div(length(heights), 2), 0), length(heights)}
  end

  defp gaps(runs, n, minimum) do
    for {true, i, size} <- runs, i > 0, i + size < n, size >= minimum * 0.4 do
      [Float.round((i + size / 2) / n, 6), max(1, round(125 - 75 * size / minimum))]
    end
  end

  def candidates?(%{"rows" => rows, "columns" => cols} = candidates)
      when is_list(rows) and is_list(cols) and map_size(candidates) == 2 do
    length(rows) <= 80 and length(cols) <= 32 and
      Enum.all?(rows ++ cols, fn
        [pos, level] -> is_number(pos) and pos > 0 and pos < 1 and level in 0..100
        _ -> false
      end) and valid?(select(candidates, 50))
  end

  def candidates?(_), do: false

  def select(candidates, level) do
    Map.new(candidates, fn {axis, lines} ->
      {axis, for([pos, min] <- lines, min <= level, do: pos)}
    end)
  end

  def valid?(%{"rows" => rows, "columns" => cols} = layout)
      when is_list(rows) and is_list(cols) do
    map_size(layout) == 2 and (length(rows) + 1) * (length(cols) + 1) <= 160 and
      Enum.all?([rows, cols], fn lines ->
        lines == Enum.sort(Enum.uniq(lines)) and
          Enum.all?(lines, &(is_number(&1) and &1 > 0 and &1 < 1))
      end)
  end

  def valid?(_), do: false

  # Detect on the crop and project separators back onto the optimized page.
  def on_page(image, {x, y, w, h}) do
    candidates = detect(image)

    %{
      "rows" =>
        for([pos, level] <- candidates["rows"], do: [(y + pos * Image.height(image)) / h, level]),
      "columns" =>
        for(
          [pos, level] <- candidates["columns"],
          do: [(x + pos * Image.width(image)) / w, level]
        )
    }
  end

  def recognize(image, language, {x, y, w, h}, rect) do
    layout = rect["layout"] || @empty
    progress = Map.get(rect, :progress, fn _ -> :ok end)
    progress.({:layout, layout})

    cond do
      rect["table_crop"] != nil ->
        # Remove grid ink in the same context as the initial scan, then OCR only this cell.
        {clean, _} = Grid.prepare(image)
        top = max(0, round(rect["top"] * h) - y)
        left = max(0, round(rect["left"] * w) - x)
        bottom = min(Image.height(clean), round(rect["bottom"] * h) - y)
        right = min(Image.width(clean), round(rect["right"] * w) - x)
        read_cell(clean, [top, left, bottom, right], language)

      rect["single"] == true or layout == @empty ->
        progress.({:cell, 1, 1, [x / w, y / h, Image.width(image) / w, Image.height(image) / h]})
        read_text(image, language)

      not valid?(layout) ->
        {:error, :layout}

      true ->
        {clean, _} = Grid.prepare(image)
        xs = columns(image, {x, y, w, h}, layout)
        ys = cuts(layout["rows"], y, h, Image.height(image))
        cells = for [top, bottom] <- ys, [left, right] <- xs, do: [top, left, bottom, right]

        read(clean, cells, language, rect["reuse"] || [], fn [t, l, b, r], index ->
          progress.(
            {:cell, index, length(cells), [(x + l) / w, (y + t) / h, (r - l) / w, (b - t) / h]}
          )
        end)
    end
  end

  def columns(image, {x, _, w, _}, layout), do: cuts(layout["columns"], x, w, Image.width(image))

  defp cuts(lines, origin, scale, size) do
    inside = for pos <- lines, p = round(pos * scale) - origin, p > 0, p < size, do: p
    [0 | inside] |> Enum.uniq() |> Kernel.++([size]) |> Enum.chunk_every(2, 1, :discard)
  end

  defp read(image, cells, language, reuse, progress) do
    cached = Enum.group_by(reuse, & &1["bounds"])

    Enum.reduce_while(cells, {:ok, []}, fn bounds, {:ok, acc} ->
      progress.(bounds, length(acc) + 1)

      case Map.fetch(cached, bounds) do
        {:ok, words} ->
          restored =
            Enum.map(words, fn w ->
              %{
                text: w["text"],
                confidence: w["confidence"],
                disputed: w["disputed"],
                choices: w["choices"],
                bbox: List.to_tuple(w["bbox"]),
                cell: w["cell"],
                bounds: bounds
              }
            end)

          {:cont, {:ok, [restored | acc]}}

        :error ->
          case read_cell(image, bounds, language) do
            {:ok, words} -> {:cont, {:ok, [words | acc]}}
            error -> {:halt, error}
          end
      end
    end)
    |> case do
      {:ok, blocks} -> {:ok, blocks |> Enum.reverse() |> List.flatten()}
      error -> error
    end
  end

  # Give edge characters white space without including ink from adjacent cells.
  @margin 10
  defp read_text(image, language) do
    scale =
      if Image.width(image) * Image.height(image) <= 2_000_000 and small_print?(image),
        do: 2,
        else: 1

    case read_text(image, language, scale) do
      {:ok, []} when scale == 2 -> read_text(image, language, 1)
      result -> result
    end
  end

  defp read_text(image, language, scale) do
    width = Image.width(image)
    height = Image.height(image)
    scaled = if scale == 2, do: Operation.resize!(image, scale), else: image

    padded =
      Operation.embed!(
        scaled,
        @margin,
        @margin,
        width * scale + 2 * @margin,
        height * scale + 2 * @margin,
        extend: :VIPS_EXTEND_WHITE
      )

    with {:ok, words} <- recognize_words(padded, language) do
      # Keep the original pixel coordinates for highlights, grouping and later rereads.
      {:ok,
       for word <- words do
         {l, t, r, b} = word.bbox

         box =
           {max(0, floor((l - @margin) / scale)), max(0, floor((t - @margin) / scale)),
            min(width, ceil((r - @margin) / scale)), min(height, ceil((b - @margin) / scale))}

         %{word | bbox: box}
       end}
    end
  end

  # Isolated words lack the context of a sentence. Retry only uncertain single words.
  defp recognize_words(image, mode) do
    {language, retry} =
      case mode do
        {language, path} -> {language, {"en+de", path}}
        language -> {language, "en+de"}
      end

    with {:ok, [%{confidence: score} = first]} when score < 50 and language != "en+de" <-
           OCR.recognize(image, mode) do
      case OCR.recognize(image, retry) do
        {:ok, [second]} ->
          chosen = if second.confidence >= 75, do: second, else: first

          if first.text == second.text do
            {:ok, [chosen]}
          else
            choices = [choice(first, language), choice(second, "en+de")]
            {:ok, [Map.merge(chosen, %{disputed: true, choices: choices})]}
          end

        _ ->
          {:ok, [first]}
      end
    end
  end

  defp choice(word, language) do
    %{"language" => language, "text" => word.text, "confidence" => word.confidence}
  end

  defp small_print?(image) do
    {_, rows, _} = Grid.profiles(image)
    {height, _} = rows |> runs(0.012) |> merge_specks() |> text_height()
    height in 4..15
  end

  defp read_cell(image, [y, x, b, r] = bounds, language) do
    with true <- r - x >= 4 and b - y >= 4,
         {:ok, cell} <- Operation.extract_area(image, x, y, r - x, b - y),
         true <- elem(Operation.min!(cell), 0) <= 220,
         {:ok, words} <- read_text(cell, language) do
      {:ok,
       for word <- words do
         {l, t, right, bottom} = word.bbox

         Map.merge(word, %{
           bbox: {l + x, t + y, right + x, bottom + y},
           cell: [y, x],
           bounds: bounds
         })
       end}
    else
      false -> {:ok, []}
      error -> error
    end
  end
end
