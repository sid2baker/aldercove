defmodule Aldercove.Medication.Recognize do
  @moduledoc "Read a medication plan selection locally and turn recognized cells into unverified drafts."
  alias Aldercove.Medication.Draft
  alias Aldercove.Scanning.Page
  use Jido.Flow, name: "medication_recognition"

  flow do
    step "load", request <- input(:request) do
      with {:ok, image, _} <- Aldercove.Medication.Plan.page(request.plan, request.page) do
        {:ok, %{image: image, page: request.page, rect: request.rect}}
      end
    end

    step "read", scan <- result("load") do
      with {:ok, items} <-
             Page.recognize_image(scan.image, scan.page, with_dictionary(scan.rect)) do
        {:ok, %{items: items}}
      end
    end

    output(result("read"))
  end

  def recognize(id, page, rect, token) do
    with {:ok, plan} <- Aldercove.Medication.get_plan(id, actor: token, load: [:images]),
         {:ok, %{items: items}} <- run(%{request: %{plan: plan, page: page, rect: rect}}, %{}) do
      {:ok, items}
    end
  end

  # Load the current word list only for an explicit reread, never once per table cell.
  def with_dictionary(%{"single" => true, "language" => language} = rect) do
    path = Aldercove.Medication.Dictionary.path()

    case File.stat(path) do
      {:ok, %{size: size}} when size > 0 -> %{rect | "language" => {language, path}}
      _ -> rect
    end
  end

  def with_dictionary(rect), do: rect

  def cropped_rows(data, page, previous, id, box, view) do
    for row <- rows(data, page, previous) do
      source =
        if view == Aldercove.Scanning.Adjustment.default(),
          do: row["source"],
          else: Map.put(row["source"], "view", view)

      Map.merge(row, %{"crop_id" => id, "crop" => box, "source" => source})
    end
  end

  def rows(data, page, previous) do
    data
    |> Page.regroup(page, 50)
    |> prefill(data)
    |> Draft.retain_mapping(previous)
  end

  # Preserve the physical columns, including empty cells between populated ones.
  def prefill(rows, %{
        "words" => [%{"bounds" => [_, _, _, _]} | _] = words,
        "columns" => columns,
        "origin" => [ox, oy, w, h]
      }) do
    grouped = Enum.chunk_by(words, &hd(&1["cell"]))
    used = MapSet.new(words, &List.last(&1["cell"]))
    width = List.last(List.last(columns))
    # A table's outer borders also generate narrow, empty margin strips.
    columns =
      Enum.reject(columns, fn [l, r] ->
        (l == 0 or r == width) and r - l < width * 0.1 and not MapSet.member?(used, l)
      end)

    texts =
      Enum.map(grouped, fn band ->
        band
        |> Enum.map(fn word ->
          %{
            cell: word["cell"],
            text: word["text"],
            bbox: word["bbox"] && List.to_tuple(word["bbox"])
          }
        end)
        |> columns()
      end)

    {rows, names} = assign_fields(rows, texts)

    Enum.zip_with([rows, grouped, texts], fn [row, band, values] ->
      [top, _, bottom, _] = hd(band)["bounds"]
      cells_by_x = Enum.group_by(band, &List.last(&1["cell"]))

      cells =
        for [l, r] <- columns do
          readings = Map.get(cells_by_x, l, [])
          text = Map.get(values, l, "")
          box = [(ox + l) / w, (oy + top) / h, (r - l) / w, (bottom - top) / h]
          field = names[l]

          %{
            "original" => text,
            "text" => text,
            "box" => box,
            "field" => field,
            "choices" => if(length(readings) == 1, do: hd(readings)["choices"]),
            "disputed" => Enum.any?(readings, & &1["disputed"]),
            "confidence" => Enum.min(Enum.map(readings, & &1["confidence"]), fn -> nil end)
          }
        end

      row = row |> Map.drop(~w(confidence disputed choices)) |> Map.put("cells", cells)
      if band == hd(grouped) and map_size(names) > 0, do: Map.put(row, "header", true), else: row
    end)
  end

  def prefill(rows, _) do
    Enum.map(rows, fn row ->
      cell = %{
        "text" => row["text"],
        "original" => row["text"],
        "box" => row["source"]["box"],
        "confidence" => row["confidence"],
        "disputed" => row["disputed"],
        "choices" => row["choices"],
        "field" => nil
      }

      row |> Map.drop(~w(confidence disputed choices)) |> Map.put("cells", [cell])
    end)
  end

  def fields(rows, [%{cell: [_, _]} | _] = words) do
    texts = words |> Enum.chunk_by(&hd(&1.cell)) |> Enum.map(&columns/1)
    elem(assign_fields(rows, texts), 0)
  end

  def fields(rows, _), do: rows

  defp assign_fields([header | rows], [titles | cells]) do
    names = Draft.headings(titles)

    if map_size(names) > 0 do
      {[
         header
         | Enum.zip_with(rows, cells, fn row, columns ->
             values =
               for {x, key} <- names,
                   text = columns[x],
                   value = Draft.value(key, text),
                   into: %{},
                   do: {key, value}

             Map.put(row, "fields", values)
           end)
       ], names}
    else
      {[header | rows], names}
    end
  end

  defp assign_fields(rows, _), do: {rows, %{}}

  defp columns(words) do
    words
    |> Enum.chunk_by(& &1.cell)
    |> Map.new(fn [first | _] = cell ->
      {List.last(first.cell), Page.cell_text(cell)}
    end)
  end
end
