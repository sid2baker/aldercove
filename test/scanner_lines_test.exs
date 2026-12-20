defmodule Aldercove.ScannerLinesTest do
  use ExUnit.Case, async: true
  alias Aldercove.Scanning.{Grid, Page}
  alias Vix.Vips.Image

  test "grid suppression preserves the original and the text inside a cell" do
    pixels =
      for y <- 0..199, x <- 0..299, into: <<>> do
        if x in [20, 150, 280] or y in [10, 100, 180] or (x in 65..69 and y in 35..55) or
             (x in 23..24 and rem(y, 10) < 4),
           do: <<0>>,
           else: <<255>>
      end

    {:ok, image} = Image.new_from_binary(pixels, 300, 200, 1, :VIPS_FORMAT_UCHAR)
    {clean, {rows, columns}} = Grid.prepare(image)
    assert length(rows) == 3
    assert length(columns) == 3
    assert {:ok, ^pixels} = Image.write_to_binary(image)
    assert {:ok, data} = Image.write_to_binary(clean)
    assert :binary.at(data, 100 * 300 + 67) == 255
    assert :binary.at(data, 45 * 300 + 67) == 0
    # The vertical strokes beside the first column border must survive cleanup.
    assert :binary.at(data, 42 * 300 + 23) == 0
  end

  test "dotted horizontal separators are removed without erasing nearby text" do
    pixels =
      for y <- 0..79, x <- 0..99, into: <<>> do
        cond do
          x in 20..50 and y in 35..39 -> <<0>>
          y in [10, 40, 70] and rem(x, 4) != 0 -> <<190>>
          true -> <<255>>
        end
      end

    {:ok, image} = Image.new_from_binary(pixels, 100, 80, 1, :VIPS_FORMAT_UCHAR)
    {clean, _} = Grid.prepare(image)
    {:ok, data} = Image.write_to_binary(clean)
    assert :binary.at(data, 10 * 100 + 1) == 255
    assert :binary.at(data, 70 * 100 + 1) == 255
    assert :binary.at(data, 39 * 100 + 21) == 0
  end

  defp lines(boxes, level \\ 50) do
    boxes
    |> Enum.with_index(fn box, i -> %{text: to_string(i), bbox: box} end)
    |> Page.line_items(1, {0, 0, 200, 200}, level)
  end

  test "the same words form blocks, lines, columns or individual words" do
    boxes = [{1, 0, 20, 10}, {23, 0, 30, 10}, {80, 0, 90, 10}, {1, 20, 15, 30}]
    assert Enum.map(lines(boxes, 0), & &1["text"]) == ["0 1 2 3"]
    assert Enum.map(lines(boxes, 50), & &1["text"]) == ["0 1 2", "3"]
    assert Enum.map(lines(boxes, 75), & &1["text"]) == ["0 1", "2", "3"]
    assert Enum.map(lines(boxes, 100), & &1["text"]) == ["0", "1", "2", "3"]
  end

  test "a tall word does not pull the next small lines into its rectangle" do
    items =
      lines([
        {2, 10, 12, 20},
        {15, 10, 22, 20},
        {25, 4, 33, 28},
        {20, 21, 28, 31},
        {31, 21, 39, 31},
        {42, 16, 49, 39},
        {30, 32, 38, 42}
      ])

    assert Enum.map(items, & &1["text"]) == ["0 1 2", "3 4 5", "6"]
    assert Enum.all?(items, &(&1["source"]["page"] == 1))
    [first, second, third] = Enum.map(items, & &1["source"]["box"])
    assert Enum.at(first, 1) < Enum.at(second, 1)
    assert Enum.at(second, 1) < Enum.at(third, 1)
  end

  test "a leftward reset separates closely spaced overlapping lines" do
    items = lines([{5, 10, 25, 20}, {40, 10, 60, 20}, {5, 15, 20, 25}, {40, 15, 60, 25}])
    assert Enum.map(items, & &1["text"]) == ["0 1", "2 3"]
  end

  test "punctuation and large horizontal gaps stay on the same line" do
    assert [%{"text" => "0 1 2 3"}] =
             lines([{1, 16, 4, 19}, {6, 8, 24, 20}, {26, 7, 30, 10}, {155, 9, 175, 19}])

    assert lines([]) == []
  end
end
