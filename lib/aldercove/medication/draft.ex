defmodule Aldercove.Medication.Draft do
  @moduledoc "Unverified medication fields and their source-column assignments."
  @primary ~w(active_ingredient product strength form dose dosage_unit notes indication)
  @slots ~w(morning noon evening night)
  @other ~w(description pzn package_size package route start_date end_date as_needed maximum_daily_dose weekday)
  @combinations ~w(active_ingredient_2 strength_2 active_ingredient_3 strength_3)
  @keys @primary ++ @slots ++ @other ++ @combinations

  def primary, do: @primary
  def slots, do: @slots
  def other, do: @other
  def combinations, do: @combinations
  def keys, do: @keys
  # Existing selections store one key or nil. Only combined columns need a list.
  def attributes(cell), do: List.wrap(cell["field"])

  def mapping?(keys) when is_list(keys),
    do:
      length(keys) in 2..length(@keys) and keys == Enum.uniq(keys) and
        Enum.all?(keys, &(&1 in @keys))

  def mapping?(field), do: field in [nil, "ignore" | @keys]

  @headings %{
    "active_ingredient" =>
      ~w(wirkstoff wirkstoffe wirkstoffname) ++ ["active ingredient", "ingredient"],
    "product" =>
      ~w(präparat handelsname arzneimittelname medikamentenname produkt product) ++
        ["trade name", "brand name", "drug name"],
    "description" => ~w(medikament arzneimittel medikation medication description drug),
    "strength" => ~w(stärke wirkstärke strength),
    "form" => ~w(form darreichungsform arzneiform) ++ ["dosage form"],
    "dose" => ~w(dosierung dosierschema einnahmeschema einnahme dosage dose),
    "dosage_unit" => ~w(dosiereinheit einheit) ++ ["dose unit", "dosage unit"],
    "notes" => ~w(hinweis hinweise bemerkung bemerkungen instructions notes),
    "indication" => ~w(behandlungsgrund grund indikation indication),
    "pzn" => ~w(pzn pharmazentralnummer),
    "package_size" => ~w(packungsgröße packungsgrösse normgröße) ++ ["package size"],
    "package" => ~w(packung package),
    "route" => ~w(applikationsweg anwendungsweg route),
    "start_date" => ~w(einnahmebeginn beginn von) ++ ["start date"],
    "end_date" => ~w(einnahmeende ende bis) ++ ["end date"],
    "as_needed" => ~w(bedarfsmedikation bedarf) ++ ["bei bedarf", "as needed"],
    "maximum_daily_dose" => ["maximale tagesdosis", "max. tagesdosis", "maximum daily dose"],
    "weekday" => ~w(wochentag weekday),
    "morning" => ~w(morgens früh morning),
    "noon" => ~w(mittags noon),
    "evening" => ~w(abends evening),
    "night" => ~w(nachts nacht night) ++ ["zur nacht"]
  }
  @separator ~r/[^[:alnum:]]/u
  @lookup for {key, aliases} <- @headings,
              title <- aliases,
              into: %{},
              do: {String.replace(title, @separator, ""), key}

  defp heading(title) do
    label = title |> String.downcase() |> String.replace(@separator, "")
    @lookup[label] || approximate_heading(label)
  end

  # Only tolerate OCR errors in longer labels with an unambiguous match.
  defp approximate_heading(label) do
    size = String.length(label)

    if size in 6..25 do
      matches =
        for {title, key} <- @lookup,
            abs(String.length(title) - size) <= 1,
            one_typo?(label, title),
            do: key

      case Enum.uniq(matches) do
        [key] -> key
        _ -> nil
      end
    end
  end

  defp one_typo?(label, title) do
    edits = String.myers_difference(label, title) |> Keyword.delete(:eq)

    Enum.all?([:ins, :del], fn kind ->
      edits |> Keyword.get_values(kind) |> Enum.join() |> String.length() <= 1
    end)
  end

  def headings(titles) do
    names = for {x, title} <- titles, key = heading(title), do: {x, key}

    keys = Enum.map(names, &elem(&1, 1))

    if length(keys) >= 2 and
         Enum.any?(keys, &(&1 in ~w(product active_ingredient description pzn))) and
         Enum.uniq(keys) == keys, do: Map.new(names), else: %{}
  end

  def scanned?(row), do: !!(row["source"]["box"] || row["crop_id"] || row["cells"])

  def empty?(row), do: String.trim(row["text"]) == "" and is_nil(row["original_index"])

  # A full scan replaces every OCR row on a page. Editing lines only replaces that crop.
  def replace_rows(items, rows, page, scope) do
    remaining = Enum.reject(items, fn row -> empty?(row) or replaced?(row, page, scope) end)
    {before, rest} = Enum.split_while(remaining, &((&1["source"]["page"] || page) < page))
    before ++ rows ++ rest
  end

  defp replaced?(row, page, :page), do: scanned?(row) and row["source"]["page"] == page
  defp replaced?(row, _, {:crop, id}), do: row["crop_id"] == id

  def clean(fields) do
    fields
    |> Map.take(@keys)
    |> Map.reject(fn {_, v} -> is_binary(v) and String.trim(v) == "" end)
  end

  def valid?(fields) when is_map(fields) do
    Enum.all?(fields, fn {key, v} -> key in @keys and is_binary(v) and byte_size(v) <= 2000 end)
  end

  def valid?(_), do: false

  def complete?(fields) do
    (fields["product"] != nil or fields["active_ingredient"] != nil) and
      (fields["dose"] != nil or Enum.all?(@slots, &Map.has_key?(fields, &1))) and
      (fields["pzn"] == nil or Regex.match?(~r/^[0-9]{8}$/, fields["pzn"])) and
      fields["as_needed"] in [nil, "yes", "no"]
  end

  def value("as_needed", text) do
    case String.downcase(String.trim(text)) do
      yes when yes in ["ja", "yes"] -> "yes"
      no when no in ["nein", "no"] -> "no"
      _ -> nil
    end
  end

  def value(_, text), do: if(String.trim(text) != "", do: text)

  # Only split a complete, unambiguous description. Never infer a dose.
  @description ~r/\A(?<name>[\p{L}][\p{L} .-]*?)\s+(?<strength>\d+(?:[.,]\d+)?\s*(?:mg|g|µg|μg|mcg|ml|%))(?:\s+(?<form>(?:Film|Retard)?Tablette(?:n)?|Kapseln?|Tropfen|Lösung|Tablets?|Capsules?))?\z/iu
  def describe(%{"header" => true} = row), do: row

  def describe(row) do
    fields = row["fields"] || %{}
    text = fields["description"] || row["text"]
    parts = extract(%{"field" => ~w(product strength form), "text" => text})

    if fields["product"] || fields["active_ingredient"] || parts == %{} ||
         String.contains?(parts["product"] || "", " "),
       do: row,
       else: Map.put(row, "fields", Map.merge(parts, fields))
  end

  defp extract(%{"field" => keys, "text" => text}) when is_list(keys) do
    names = Enum.filter(keys, &(&1 in ["product", "active_ingredient"]))
    parts = Regex.named_captures(@description, String.trim(text)) || %{}
    parts = if length(names) == 1, do: Map.put(parts, hd(names), parts["name"]), else: parts

    parts |> Map.take(keys) |> Map.reject(fn {_, value} -> value in [nil, ""] end)
  end

  defp extract(%{"field" => key, "text" => text}) when key in @keys do
    if v = value(key, text), do: %{key => v}, else: %{}
  end

  defp extract(_), do: %{}

  def result_box(%{"cells" => cells}, col), do: Enum.at(cells, col)["box"]
  def result_box(row, _), do: row["source"]["box"]

  def part_keys(row, col) do
    keys = attributes(Enum.at(row["cells"] || [row], col))
    if length(keys) > 1 && !row["header"], do: keys, else: []
  end

  def correct(row, col, text, parts) do
    parts
    |> Map.take(part_keys(row, col))
    |> Enum.reduce(edit_text(row, col, text), fn {key, value}, acc ->
      # Unchanged form values must not undo fields extracted from corrected text.
      if value == (row["fields"][key] || ""), do: acc, else: edit_part(acc, key, value)
    end)
    |> mark_checked(col)
  end

  defp mark_checked(%{"cells" => cells} = row, col) do
    Map.put(row, "cells", List.update_at(cells, col, &mark_checked/1))
  end

  defp mark_checked(row, _col), do: mark_checked(row)

  defp mark_checked(cell) do
    if !cell["edited"] && (cell["disputed"] || is_number(cell["confidence"])),
      do: Map.put(cell, "checked", true),
      else: cell
  end

  def edit_text(%{"cells" => cells} = row, col, text) do
    changed =
      List.update_at(cells, col, fn
        %{"text" => ^text} = cell -> cell
        cell -> Map.merge(cell, %{"text" => text, "edited" => true})
      end)

    if changed == cells, do: row, else: update(row, changed)
  end

  def edit_text(%{"text" => text} = row, _, text), do: row

  def edit_text(row, _, text) do
    row
    |> Map.put("text", text)
    |> update_in(["source"], &Map.delete(&1, "automatic"))
    |> Map.drop(~w(fields decision confidence disputed choices checked))
  end

  def reread_cell(row, col, reading) do
    cells =
      List.update_at(row["cells"], col, fn cell ->
        cell
        |> Map.drop(~w(edited checked choices))
        |> Map.merge(Map.take(reading, ~w(text confidence disputed choices)))
      end)

    row |> Map.drop(~w(anchor cell_anchors crop_anchor)) |> update(cells)
  end

  def edit_part(%{"cells" => cells} = row, key, text) do
    if !row["header"] && Enum.any?(cells, &(is_list(&1["field"]) && key in &1["field"])) do
      fields = row["fields"] || %{}

      updated =
        if v = value(key, text), do: Map.put(fields, key, v), else: Map.delete(fields, key)

      Map.put(row, "fields", updated)
    else
      row
    end
  end

  def edit_part(row, _, _), do: row

  # Recompute only affected draft keys, keeping unrelated manual corrections.
  def update(row, cells) do
    fields =
      Enum.zip(row["cells"], cells)
      |> Enum.reduce(row["fields"] || %{}, fn {old, new}, acc ->
        cond do
          old["field"] == new["field"] and old["text"] == new["text"] ->
            acc

          row["header"] ->
            Map.drop(acc, attributes(old))

          old["text"] == new["text"] and is_list(old["field"]) and is_list(new["field"]) ->
            # Adding another attribute must not undo a correction or refill a cleared field.
            additions = Map.drop(extract(new), attributes(old))
            acc |> Map.drop(attributes(old) -- attributes(new)) |> Map.merge(additions)

          true ->
            acc |> Map.drop(attributes(old)) |> Map.merge(extract(new))
        end
      end)

    text = cells |> Enum.map(& &1["text"]) |> Enum.reject(&(&1 == "")) |> Enum.join(" ")
    Map.merge(row, %{"cells" => cells, "text" => text, "fields" => fields})
  end

  # Keep a manual mapping on a fresh OCR pass only if the column boundaries still match.
  def retain_mapping([current | _] = rows, %{"cells" => previous} = first) do
    if !!first["header"] == !!current["header"] and spans(previous) == spans(current["cells"]) do
      Enum.map(rows, fn row ->
        cells =
          Enum.zip_with(row["cells"], previous, fn cell, old ->
            Map.put(cell, "field", old["field"])
          end)

        fields =
          if row["header"], do: %{}, else: Enum.reduce(cells, %{}, &Map.merge(&2, extract(&1)))

        Map.merge(row, %{"cells" => cells, "fields" => fields})
      end)
    else
      rows
    end
  end

  def retain_mapping(rows, _), do: rows

  defp spans(cells), do: Enum.map(cells, fn %{"box" => [x, _, w, _]} -> {x, w} end)

  def map_column(items, index, col, field) do
    with true <- mapping?(field),
         %{"cells" => cells} = first <- Enum.at(items, index),
         true <- col >= 0 and col < length(cells),
         used = Enum.flat_map(List.delete_at(cells, col), &attributes/1),
         false <- Enum.any?(List.wrap(field), &(&1 in @keys and &1 in used)) do
      {:ok,
       Enum.with_index(items, fn row, i ->
         if i == index or
              (first["crop_id"] != nil and row["crop_id"] == first["crop_id"] and
                 is_list(row["cells"])) do
           update(row, List.update_at(row["cells"], col, &Map.put(&1, "field", field)))
         else
           row
         end
       end)}
    else
      _ -> :error
    end
  end
end
