defmodule Aldercove.LayoutTest do
  use ExUnit.Case
  alias Aldercove.Scanning.{Adjustment, Layout, Page}
  alias Vix.Vips.Image

  test "a repeated gutter and wider paragraph gaps preserve wrapped lines" do
    pixels =
      for y <- 0..159, x <- 0..299, into: <<>> do
        first = y in 10..20 or y in 60..70 or y in 110..120
        wrapped = y in 25..35 or y in 75..85

        if (first and (x in 10..160 or x in 225..280)) or (wrapped and x in 10..75),
          do: <<0>>,
          else: <<255>>
      end

    {:ok, image} = Image.new_from_binary(pixels, 300, 160, 1, :VIPS_FORMAT_UCHAR)
    candidates = Layout.detect(image)
    assert Layout.candidates?(candidates)
    assert %{"columns" => [x], "rows" => [a, b]} = Layout.select(candidates, 50)
    assert x > 160 / 300 and x < 225 / 300
    assert a > 35 / 160 and a < 60 / 160
    assert b > 85 / 160 and b < 110 / 160
    assert length(Layout.select(candidates, 100)["rows"]) == 4
  end

  test "only unchanged cells are reused after a separator moves" do
    {:ok, image} = Image.new_from_file("test/fixtures/table.png")
    layout = Layout.select(Layout.detect(image), 50)

    rect = %{
      "left" => 0,
      "top" => 0,
      "right" => 1,
      "bottom" => 1,
      "layout" => layout,
      "language" => "en",
      "return_words" => true
    }

    assert {:ok, [data]} = Page.recognize_image(image, 1, rect)
    [left, _, right] = layout["columns"]
    reuse = Enum.map(data["words"], &Map.put(&1, "text", "cached"))
    moved = Map.put(layout, "columns", [left, 0.66, right])

    assert {:ok, [changed]} =
             Page.recognize_image(
               image,
               1,
               Map.merge(rect, %{"layout" => moved, "reuse" => reuse})
             )

    refute Enum.any?(changed["words"], &(&1["text"] == "cached"))
    added = Map.put(layout, "columns", [left, 0.6505, 0.85, right])

    assert {:ok, [partial]} =
             Page.recognize_image(
               image,
               1,
               Map.merge(rect, %{"layout" => added, "reuse" => reuse})
             )

    assert Enum.any?(partial["words"], &(&1["text"] == "cached"))
    assert Enum.any?(partial["words"], &(&1["text"] == "Two"))
  end

  test "reading a cell again after moving both separators matches the table scan" do
    {:ok, image} = Image.new_from_file("test/fixtures/table.png")
    crop = %{"left" => 0, "top" => 0, "right" => 1, "bottom" => 1}
    layout = %{"rows" => [0.52], "columns" => [0.66]}

    scan =
      Map.merge(crop, %{
        "layout" => layout,
        "crop" => true,
        "language" => "en",
        "return_words" => true
      })

    assert {:ok, [data]} = Page.recognize_image(image, 1, scan)
    rows = Aldercove.Medication.Recognize.rows(data, 1, nil)
    assert length(rows) == 2
    assert Enum.map(hd(rows)["cells"], & &1["text"]) == ["Fresh apples\nfrom the farm", "Five"]
    assert hd(rows)["text"] == "Fresh apples\nfrom the farm Five"

    for row <- rows, %{"box" => [x, y, w, h], "text" => expected} <- row["cells"] do
      refute expected == ""

      cell = %{
        "left" => x,
        "top" => y,
        "right" => x + w,
        "bottom" => y + h,
        "table_crop" => crop,
        "language" => "en",
        "single" => true
      }

      assert {:ok, [%{"text" => ^expected}]} = Page.recognize_image(image, 1, cell)
    end
  end

  test "tight small print retains leading letters and digits and stays inside its cell" do
    {:ok, image} = Image.new_from_file("test/fixtures/small-print.png")

    rect = %{
      "left" => 0,
      "top" => 0,
      "right" => 1,
      "bottom" => 1,
      "layout" => %{"rows" => [], "columns" => [88 / 127]},
      "return_words" => true
    }

    for language <- Aldercove.Scanning.OCR.languages() do
      assert {:ok, [data]} = Page.recognize_image(image, 1, Map.put(rect, "language", language))
      assert Enum.map(data["words"], & &1["text"]) == ["Paracetamol", "500mg"]

      for %{"bbox" => [l, t, r, b], "bounds" => [y, x, bottom, right]} <- data["words"] do
        assert x <= l and l < r and r <= right
        assert y <= t and t < b and b <= bottom
      end
    end
  end

  test "oversized, duplicated and unsorted layouts are rejected" do
    for lines <- [[0.5, 0.5], [1.2], [0.8, 0.2], Enum.map(1..160, &(&1 / 200))] do
      refute Layout.valid?(%{"rows" => lines, "columns" => []})
    end
  end

  if File.exists?("test/fixtures/private/example2.jpeg") do
    @tag :private_scan
    test "a short schedule between faint rules survives the full scan and a reread" do
      {:ok, image} = Image.new_from_file("test/fixtures/private/example2.jpeg")
      view = %{Adjustment.default() | "mode" => "auto", "tilt" => 14}
      crop = %{"left" => 0, "top" => 0, "right" => 1, "bottom" => 1}

      rect =
        Map.merge(crop, %{
          "view" => view,
          "language" => "de",
          "return_words" => true,
          "crop" => true
        })

      {:ok, [data]} = Page.recognize_image(image, 1, rect)
      rows = Aldercove.Medication.Recognize.rows(data, 1, nil)
      cells = Enum.map(rows, &List.last(&1["cells"]))
      assert Enum.count(cells, &(&1["text"] != "")) == 11
      cell = Enum.find(cells, &(&1["text"] == "2-2-2 Stück"))
      assert cell
      [x, y, w, h] = cell["box"]

      read = %{
        "view" => view,
        "language" => "de",
        "table_crop" => crop,
        "single" => true,
        "left" => x,
        "top" => y,
        "right" => x + w,
        "bottom" => y + h
      }

      assert {:ok, [%{"text" => "2-2-2 Stück"}]} = Page.recognize_image(image, 1, read)
    end
  end

  if File.exists?("test/fixtures/private/example1.jpeg") do
    @tag :private_scan
    test "isolated strengths survive table cleanup and recognition" do
      {:ok, image} = Image.new_from_file("test/fixtures/private/example1.jpeg")
      view = %{Adjustment.default() | "mode" => "auto", "tilt" => 2}

      rect = %{
        "left" => 0,
        "top" => 0,
        "right" => 1,
        "bottom" => 1,
        "view" => view,
        "return_words" => true,
        "language" => "de"
      }

      assert {:ok, [data]} = Page.recognize_image(image, 1, rect)

      for expected <- ["10mg", "47,77mg", "500mg"] do
        found = Enum.any?(data["words"], &(&1["text"] == expected))
        assert found, "missing expected reading #{expected}"
      end
    end
  end

  for {name, tilt, rows, cols} <- [{"example1.jpeg", 2, 10, 9}, {"example2.jpeg", 14, 11, 1}],
      path = "test/fixtures/private/" <> name,
      File.exists?(path) do
    @tag :private_scan
    test "layout of #{name} on the optimized page" do
      {:ok, img} = Image.new_from_file(unquote(path))

      image =
        Adjustment.render(img, %{Adjustment.default() | "mode" => "auto", "tilt" => unquote(tilt)})

      layout = Layout.select(Layout.detect(image), 50)
      assert length(layout["rows"]) == unquote(rows)
      assert length(layout["columns"]) == unquote(cols)

      if unquote(cols) == 1 do
        # The right column has eleven distinct text bands below a heading.
        starts = [56, 103, 131, 158, 204, 232, 278, 324, 407, 453, 499]

        indices =
          Enum.map(starts, fn y -> Enum.count(layout["rows"], &(&1 * Image.height(image) < y)) end)

        assert indices == Enum.to_list(1..11)
      end
    end
  end
end
