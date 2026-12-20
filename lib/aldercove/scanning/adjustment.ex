defmodule Aldercove.Scanning.Adjustment do
  @moduledoc "Reversible per-page orientation and contrast, shared by preview and OCR."
  alias Vix.Vips.{Image, Operation}

  @default %{"turn" => 0, "tilt" => 0, "mode" => "color", "threshold" => 160}
  def default, do: @default

  # Fine angles are stored as tenths of a degree.
  def valid?(%{"turn" => turn, "tilt" => tilt, "mode" => mode, "threshold" => threshold} = view) do
    map_size(view) == 4 and turn in 0..3 and tilt in -450..450 and
      mode in ~w(color gray bw auto) and threshold in 1..254
  end

  def valid?(_), do: false

  def parse(params) do
    with {turn, ""} <- Integer.parse(params["turn"] || "0"),
         {tilt, ""} <- Integer.parse(params["tilt"] || "0"),
         {threshold, ""} <- Integer.parse(params["threshold"] || "160"),
         view = %{
           "turn" => turn,
           "tilt" => tilt,
           "threshold" => threshold,
           "mode" => params["mode"] || "color"
         },
         true <- valid?(view) do
      {:ok, view}
    else
      _ -> {:error, :adjustment}
    end
  rescue
    ArgumentError -> {:error, :adjustment}
    FunctionClauseError -> {:error, :adjustment}
  end

  def url(path, view) when view in [nil, @default], do: path
  def url(path, view), do: path <> "?" <> URI.encode_query(view)

  defp angle(view), do: view["turn"] * 90 + view["tilt"] / 10

  def check(image, view) do
    # A thin panoramic input can expand into a huge square when rotated.
    if valid?(view) and
         (view["tilt"] == 0 or (Image.width(image) + Image.height(image)) ** 2 <= 160_000_000),
       do: :ok,
       else: {:error, :adjustment}
  end

  def automatic(image, language) do
    with {:ok, turn, tilt} <- detect(image, language),
         view = %{@default | "mode" => "auto", "turn" => turn, "tilt" => tilt},
         :ok <- check(image, view) do
      {:ok, view, Image.width(image) / Image.height(image)}
    end
  end

  def render(image, @default), do: image

  def render(image, view) do
    image = flatten(image)
    image = if view["mode"] == "auto", do: optimize(image), else: image

    rotated =
      case view["tilt"] do
        0 -> quarter(image, view["turn"])
        _ -> Operation.rotate!(image, angle(view), background: [255])
      end

    case view["mode"] do
      mode when mode in ["color", "auto"] ->
        rotated

      "gray" ->
        gray(rotated)

      "bw" ->
        Operation.relational_const!(gray(rotated), :VIPS_OPERATION_RELATIONAL_MORE, [
          view["threshold"]
        ])
    end
  end

  # Stretch the ink-to-paper range without binarizing faint strokes.
  # Measure before rotation so the white corners do not affect the paper level.
  defp optimize(image) do
    gray = gray(image)
    low = Operation.percent!(gray, 1)
    high = Operation.percent!(gray, 99)

    if high - low >= 24 and high - low < 255 do
      gain = 255 / (high - low)
      Operation.linear!(gray, [gain], [-low * gain], uchar: true)
    else
      gray
    end
  end

  defp quarter(image, 0), do: image
  defp quarter(image, 1), do: Operation.rot!(image, :VIPS_ANGLE_D90)
  defp quarter(image, 2), do: Operation.rot!(image, :VIPS_ANGLE_D180)
  defp quarter(image, 3), do: Operation.rot!(image, :VIPS_ANGLE_D270)
  defp gray(image), do: Operation.colourspace!(image, :VIPS_INTERPRETATION_B_W)

  defp flatten(image) do
    if Image.has_alpha?(image), do: Operation.flatten!(image, background: [255]), else: image
  end

  # Projection profiles cannot distinguish upright text from upside-down text.
  # Compare local OCR evidence for each direction on a bounded copy.
  def detect(image, language) do
    sample =
      image
      |> Operation.thumbnail_image!(1400, height: 1400, size: :VIPS_SIZE_DOWN)
      |> flatten()
      |> optimize()

    candidates =
      for axis <- 0..1, tilt = straighten(sample, axis), turn <- [axis, axis + 2] do
        view = %{@default | "turn" => turn, "tilt" => tilt}

        case Aldercove.Scanning.OCR.recognize(render(sample, view), language) do
          {:ok, words} ->
            score =
              for w <- words, w.confidence >= 55, reduce: 0 do
                acc -> acc + String.length(String.replace(w.text, ~r/[^[:alnum:]]/u, ""))
              end

            {score, turn, tilt}

          _ ->
            {0, turn, tilt}
        end
      end

    case Enum.max_by(candidates, &elem(&1, 0)) do
      {score, turn, tilt} when score >= 5 -> {:ok, turn, tilt}
      _ -> {:error, :uncertain}
    end
  end

  # Standard deviation and variance rank projection profiles identically.
  def straighten(image, turn) do
    {:ok, sample} =
      image
      |> Operation.thumbnail_image!(900, height: 900, size: :VIPS_SIZE_DOWN)
      |> flatten()
      |> gray()
      |> quarter(turn)
      |> Operation.invert!()
      |> Image.copy_memory()

    score = fn tenths ->
      {_, rows} =
        sample |> Operation.rotate!(tenths / 10, background: [0]) |> Operation.project!()

      {Operation.deviate!(rows), -abs(tenths)}
    end

    coarse = Enum.max_by(-450..450//10, score)
    Enum.max_by(max(-450, coarse - 10)..min(450, coarse + 10), score)
  end

  # Recompute the enclosing rectangle from the original selection on every adjustment.
  def box(box, old, new, aspect) do
    if angle(old) == angle(new) do
      box
    else
      [x, y, w, h] = box
      {ow, oh} = bounds(aspect, angle(old))
      {nw, nh} = bounds(aspect, angle(new))
      {cos, sin} = trig(angle(new) - angle(old))

      points =
        for u <- [x, x + w], v <- [y, y + h] do
          a = (u - 0.5) * ow
          b = (v - 0.5) * oh
          {clamp(0.5 + (a * cos - b * sin) / nw), clamp(0.5 + (a * sin + b * cos) / nh)}
        end

      {xs, ys} = Enum.unzip(points)
      {left, right} = Enum.min_max(xs)
      {top, bottom} = Enum.min_max(ys)
      [left, top, right - left, bottom - top]
    end
  end

  defp clamp(n), do: min(1.0, max(0.0, n))

  defp trig(degrees) do
    radians = degrees * :math.pi() / 180
    {:math.cos(radians), :math.sin(radians)}
  end

  defp bounds(aspect, degrees) do
    {cos, sin} = trig(degrees)
    {aspect * abs(cos) + abs(sin), aspect * abs(sin) + abs(cos)}
  end
end
