defmodule Aldercove.MedicationDraftTest do
  use ExUnit.Case, async: true
  alias Aldercove.Medication.{Catalog, Draft, Recognize}

  test "correcting combined text refreshes derived fields and keeps explicit corrections" do
    cell = %{
      "text" => "Example 5 mg",
      "original" => "Example 5 mg",
      "field" => ["product", "strength"]
    }

    row = %{"cells" => [cell], "fields" => %{"product" => "Example", "strength" => "5 mg"}}

    changed =
      Draft.correct(row, 0, "Example 10 mg", %{
        "product" => "Checked",
        "strength" => "5 mg",
        "dose" => "unmapped"
      })

    assert changed["fields"] == %{"product" => "Checked", "strength" => "10 mg"}
    assert [%{"original" => "Example 5 mg", "edited" => true}] = changed["cells"]
    assert Draft.correct(changed, 0, changed["text"], changed["fields"]) == changed
  end

  test "saving unchanged text acknowledges only the current OCR reading" do
    cell = %{"text" => "Example", "confidence" => 28, "disputed" => true}
    row = %{"text" => "Example", "cells" => [cell]}
    checked = Draft.correct(row, 0, "Example", %{})
    assert checked["cells"] == [Map.put(cell, "checked", true)]
    assert Draft.reread_cell(checked, 0, cell)["cells"] == [cell]
  end

  test "a wrapped instruction stays in one field beside a single-line column" do
    words =
      for {x, y, top, text} <- [
            {0, 0, 1, "Hinweise"},
            {100, 0, 1, "Präparat"},
            {0, 40, 41, "Erste"},
            {0, 40, 42, "Zeile"},
            {0, 40, 55, "Zweite"},
            {100, 40, 47, "Tabletten"}
          ] do
        left = if text == "Zeile", do: 40, else: x

        %{
          "text" => text,
          "confidence" => 90,
          "cell" => [y, x],
          "bounds" => [y, x, y + 40, x + 100],
          "bbox" => [left, top, left + 30, top + 10]
        }
      end

    data = %{"words" => words, "columns" => [[0, 100], [100, 200]], "origin" => [0, 0, 200, 80]}
    [_, row] = Recognize.rows(data, 1, nil)
    assert row["fields"]["notes"] == "Erste Zeile\nZweite"
    assert row["text"] == "Erste Zeile\nZweite Tabletten"
    assert Enum.map(row["cells"], & &1["original"]) == ["Erste Zeile\nZweite", "Tabletten"]
    edited = Draft.correct(row, 0, "A\nB", %{})
    assert edited["fields"]["notes"] == "A\nB"
    assert edited["text"] == "A\nB Tabletten"
  end

  test "a crop edit replaces only its own rows and a full scan replaces every crop on the page" do
    first = %{"text" => "one", "crop_id" => "a", "source" => %{"page" => 1}}
    second = %{first | "crop_id" => "b", "text" => "two"}
    manual = %{"text" => "manual", "source" => %{"page" => 1}}
    other = %{first | "source" => %{"page" => 2}, "crop_id" => "c"}
    fresh = %{first | "text" => "new"}
    old = [first, second, manual, other]
    assert Draft.replace_rows(old, [fresh], 1, {:crop, "a"}) == [fresh, second, manual, other]
    replaced = Draft.replace_rows(old, [fresh], 1, :page)
    assert replaced == [fresh, manual, other]
    assert Draft.replace_rows(replaced, [fresh], 1, :page) == replaced
  end

  test "German headings map data but never turn the heading itself into a prescription" do
    titles =
      ~w(Wirkstoff Handelsname Wirkstärke Darreichungsform Dosierschema Dosiereinheit Hinweise Behandlungsgrund)

    values = ["Example", "", "value", "form", "1-0-1", "unit", "note", "reason"]

    words =
      for {row, y} <- [{titles, 0}, {values, 1}], {text, x} <- Enum.with_index(row), text != "" do
        %{"text" => text, "cell" => [y, x], "bounds" => [y, x, y + 1, x + 1], "confidence" => 92}
      end

    data = %{
      "words" => words,
      "columns" => Enum.map(0..7, &[&1, &1 + 1]),
      "origin" => [0, 0, 8, 2]
    }

    [header, row] = Recognize.prefill([%{}, %{}], data)
    assert header["header"]
    refute header["fields"]
    assert Enum.map(row["cells"], & &1["field"]) == Draft.primary()
    assert row["fields"]["active_ingredient"] == "Example"
    refute row["fields"]["product"]
    assert row["fields"]["dose"] == "1-0-1"
    assert row["fields"]["indication"] == "reason"
    assert Draft.headings(%{0 => "Product", 1 => "Dose", 2 => "Dosierung"}) == %{}
  end

  test "recognizes split and noisy labels but keeps uncertain first rows for review" do
    assert Draft.headings(%{0 => "Wirk-stoff(e)", 1 => "Dosierunq:"}) == %{
             0 => "active_ingredient",
             1 => "dose"
           }

    assert Draft.headings(%{0 => "Drug Name", 1 => "Dosage\nForm"}) == %{
             0 => "product",
             1 => "form"
           }

    assert Draft.headings(%{0 => "Example", 1 => "1-0-1"}) == %{}
    assert Draft.headings(%{0 => "PZN", 1 => "D0se"}) == %{}
  end

  test "partial timing and unclear as-needed values stay unknown" do
    assert Draft.value("as_needed", "Ja") == "yes"
    assert Draft.value("as_needed", "No") == "no"
    assert Draft.value("as_needed", "?") == nil

    fields =
      Draft.clean(%{
        "product" => "Example",
        "morning" => "1",
        "noon" => "0",
        "evening" => "1",
        "night" => " ",
        "as_needed" => ""
      })

    refute Map.has_key?(fields, "night")
    refute Map.has_key?(fields, "as_needed")
    refute Draft.complete?(fields)
    assert Draft.complete?(Map.put(fields, "night", "0"))
    refute Draft.complete?(Map.merge(fields, %{"night" => "0", "pzn" => "123"}))
  end

  test "remapping updates only this crop and keeps evidence when a field is ignored" do
    row = %{
      "cells" => [
        %{"text" => "X", "original" => "x", "field" => "description"},
        %{"text" => "Y", "field" => "dose"}
      ],
      "fields" => %{"description" => "X", "dose" => "Y"},
      "crop_id" => "a"
    }

    other = %{row | "crop_id" => "b"}
    assert :error = Draft.map_column([row], 0, 0, "dose")
    assert {:ok, [a, b, ^other]} = Draft.map_column([row, row, other], 0, 0, "active_ingredient")
    assert a == b
    assert a["fields"] == %{"active_ingredient" => "X", "dose" => "Y"}
    assert {:ok, [ignored]} = Draft.map_column([a], 0, 0, "ignore")
    assert ignored["fields"] == %{"dose" => "Y"}
    assert hd(ignored["cells"])["original"] == "x"
  end

  test "combined columns use exact source fragments, retain evidence and skip headings" do
    cell = %{"field" => nil, "text" => "Beispiel 2,5 mg Filmtabletten", "box" => [0, 0, 1, 1]}
    row = %{"cells" => [cell], "crop_id" => "a"}
    header = Map.put(row, "header", true)
    keys = ~w(active_ingredient strength form)
    assert {:ok, [heading, mapped]} = Draft.map_column([header, row], 0, 0, keys)
    assert heading["fields"] == %{}

    assert mapped["fields"] == %{
             "active_ingredient" => "Beispiel",
             "strength" => "2,5 mg",
             "form" => "Filmtabletten"
           }

    assert mapped["text"] == cell["text"]
    assert Draft.edit_part(heading, "form", "invalid") == heading
    assert Draft.edit_part(mapped, "dose", "invalid") == mapped
    assert [_, reread] = Draft.retain_mapping([header, row], heading)
    assert [^row, ^row] = Draft.retain_mapping([row, row], heading)
    assert reread["fields"] == mapped["fields"]
    assert {:ok, [cleared]} = Draft.map_column([mapped], 0, 0, nil)
    assert cleared["fields"] == %{}
  end

  test "ambiguous descriptions require manual fields and cannot reuse a mapped key" do
    row = %{
      "cells" => [
        %{"text" => "Example 2 mg / 3 mg ?", "field" => nil},
        %{"text" => "?", "field" => nil}
      ]
    }

    assert {:ok, [mapped]} = Draft.map_column([row], 0, 0, ~w(product strength dose))
    assert mapped["fields"] == %{}
    refute Draft.complete?(mapped["fields"])
    assert :error = Draft.map_column([mapped], 0, 1, "strength")
    assert :error = Draft.map_column([row], 0, 0, ~w(product product))
    assert :error = Draft.map_column([row], 0, 0, ~w(ignore product))
    edited = Draft.edit_part(mapped, "product", "Example")
    assert edited["fields"] == %{"product" => "Example"}
    assert edited["cells"] == mapped["cells"]
    assert {:ok, [expanded]} = Draft.map_column([edited], 0, 0, ~w(product strength dose form))
    assert expanded["fields"] == edited["fields"]
  end

  @tag :tmp_dir
  test "structured catalog ranks matching strength and form above N3 and flags exact PZN conflicts",
       %{tmp_dir: dir} do
    path = Path.join(dir, "medications.tsv")

    File.write!(
      path,
      "00000001\tBrand A\tN3\tExample\t25 mg\tLiquid\n00000002\tBrand B\tN1\tExample\t5 mg\tTablet\n"
    )

    fields = %{"active_ingredient" => "Example", "strength" => "5mg", "form" => "Tablet"}

    assert [%{pzn: "00000002", conflicts: []}, %{conflicts: ["strength", "form"]}] =
             Catalog.search(fields, path)

    assert [%{pzn: "00000001", conflicts: ["strength", "form"]} | _] =
             Catalog.search(Map.put(fields, "pzn", "00000001"), path)
  end
end
