defmodule Aldercove.AdjustmentTest do
  use ExUnit.Case
  alias Aldercove.Scanning.{Adjustment, OCR}
  alias Vix.Vips.{Image, Operation}

  test "quarter turns and threshold are reversible from the original" do
    {:ok, image} = Image.new_from_file("test/fixtures/selection.png")
    view = %{Adjustment.default() | "turn" => 1, "mode" => "bw"}
    result = Adjustment.render(image, view)
    assert Image.width(result) == Image.height(image)
    assert Image.height(result) == Image.width(image)
    assert Image.bands(result) == 1
    assert {:ok, pixels} = Image.write_to_binary(result)
    assert Enum.uniq(:binary.bin_to_list(pixels)) |> Enum.sort() == [0, 255]
    assert Adjustment.render(image, Adjustment.default()) == image
    assert {:error, _} = Adjustment.parse(%{"turn" => "4"})
    assert {:error, _} = Adjustment.parse(%{"threshold" => "256"})
    assert {:error, _} = Adjustment.parse(%{"tilt" => "451"})
  end

  test "automatic contrast expands a faded page and preserves intermediate shades" do
    {:ok, image} = Image.new_from_file("test/fixtures/selection.png")

    faded =
      image
      |> Operation.colourspace!(:VIPS_INTERPRETATION_B_W)
      |> Operation.linear!([0.3], [145], uchar: true)

    result = Adjustment.render(faded, %{Adjustment.default() | "mode" => "auto"})
    assert Image.bands(result) == 1
    assert Operation.deviate!(result) > 2 * Operation.deviate!(faded)
    {:ok, pixels} = Image.write_to_binary(result)
    assert Enum.any?(:binary.bin_to_list(pixels), &(&1 in 1..254))
  end

  test "returning to the original angle restores the exact crop, row and cell coordinates" do
    alias Aldercove.Web.ScanEditor.Pages
    source = %{"page" => 1, "box" => [0.2, 0.3, 0.5, 0.1]}

    row = %{
      "source" => source,
      "crop" => [0.1, 0.2, 0.7, 0.3],
      "cells" => [%{"box" => [0.2, 0.3, 0.2, 0.1], "text" => "Example"}]
    }

    other = put_in(row, ["source", "page"], 2)

    [rotated, ^other] =
      Pages.reproject([row, other], 1, %{Adjustment.default() | "turn" => 1, "tilt" => 28}, 1.5)

    refute rotated["crop"] == row["crop"]
    [restored] = Pages.reproject([rotated], 1, Adjustment.default(), 1.5)
    assert Map.take(restored, Map.keys(row)) == row
  end

  test "rotated highlights remain on the same text" do
    view = %{Adjustment.default() | "turn" => 1}
    [x, y, w, h] = Adjustment.box([0.1, 0.2, 0.3, 0.4], Adjustment.default(), view, 2)
    assert_in_delta x, 0.4, 0.00001
    assert_in_delta y, 0.1, 0.00001
    assert_in_delta w, 0.4, 0.00001
    assert_in_delta h, 0.3, 0.00001
  end

  test "projection search compensates for large tilts" do
    {:ok, image} = Image.new_from_file("test/fixtures/selection.png")
    rotated = Operation.rotate!(image, 121.7, background: [255])
    assert_in_delta Adjustment.straighten(rotated, 3), Adjustment.straighten(image, 0) - 317, 3
  end

  # Optional local scans must never enter source control.
  for file <- Path.wildcard("test/fixtures/private/example*.jpeg"),
      degrees <- [96.4, 121.7, 184.3, 273.8] do
    @tag :private_scan
    test "auto orientation and deskew for #{Path.basename(file)} at #{degrees} degrees" do
      assert "de" in OCR.languages()
      {:ok, image} = Image.new_from_file(unquote(file))
      baseline = Adjustment.straighten(image, 0)
      rotated = Operation.rotate!(image, unquote(degrees), background: [255])
      assert {:ok, turn, tilt} = Adjustment.detect(rotated, "de")
      assert_in_delta unquote(degrees) + turn * 90 + tilt / 10, 360 + baseline / 10, 0.3

      corrected =
        Adjustment.render(rotated, %{
          Adjustment.default()
          | "turn" => turn,
            "tilt" => tilt,
            "mode" => "auto"
        })

      assert_in_delta Adjustment.straighten(corrected, 0), 0, 3
    end
  end
end
