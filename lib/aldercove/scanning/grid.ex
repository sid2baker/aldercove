defmodule Aldercove.Scanning.Grid do
  @moduledoc "Find physical table rules and remove their ink before OCR."
  alias Vix.Vips.{Image, MutableOperation, Operation}

  def profiles(image) do
    gray = Operation.colourspace!(image, :VIPS_INTERPRETATION_B_W)
    gray = if Image.has_alpha?(gray), do: Operation.flatten!(gray, background: [255]), else: gray

    {columns, rows} =
      gray
      |> Operation.relational_const!(:VIPS_OPERATION_RELATIONAL_LESS, [155])
      |> Operation.project!()

    {gray, counts(rows, Image.width(gray)), counts(columns, Image.height(gray))}
  end

  defp counts(profile, length) do
    {:ok, bytes} = Image.write_to_binary(profile)
    for <<ink::native-32 <- bytes>>, do: ink / (255 * length)
  end

  def rules(rows, columns) do
    horizontal = bands(rows, 0.48)
    vertical = bands(columns, 0.48)
    if length(horizontal) in 2..80 and length(vertical) in 2..32, do: {horizontal, vertical}
  end

  # Aligned letter stems next to a rule can otherwise become part of the erased band.
  defp bands(profile, threshold) do
    profile
    |> Enum.with_index()
    |> Enum.filter(fn {ink, _} -> ink >= threshold end)
    |> Enum.reduce([], fn
      {_, i}, [{start, size} | rest] when i <= start + size + 2 -> [{start, i - start + 1} | rest]
      {_, i}, acc -> [{i, 1} | acc]
    end)
    |> Enum.reverse()
    |> Enum.reject(fn {_, size} -> size > 16 end)
  end

  # Lists can have dotted separators without a full grid. Only erase thin,
  # page-wide gray bands with no dark text on or beside them.
  defp faint_rules(gray, rows) do
    {_, profile} =
      gray
      |> Operation.relational_const!(:VIPS_OPERATION_RELATIONAL_LESS, [220])
      |> Operation.project!()

    lines =
      for {y, size} <- bands(counts(profile, Image.width(gray)), 0.65),
          size <= 2,
          Enum.all?(Enum.slice(rows, max(y - 1, 0), size + 2), &(&1 < 0.01)),
          do: {y, size}

    if length(lines) in 2..80, do: {lines, []}
  end

  def prepare(image) do
    {gray, rows, cols} = profiles(image)

    case rules(rows, cols) || faint_rules(gray, rows) do
      nil ->
        {image, nil}

      {ys, xs} = grid ->
        w = Image.width(gray)
        h = Image.height(gray)

        {:ok, clean} =
          Image.mutate(gray, fn copy ->
            for {y, size} <- ys do
              top = max(0, y - 1)

              MutableOperation.draw_rect!(copy, [255], 0, top, w, min(h, y + size + 1) - top,
                fill: true
              )
            end

            for {x, size} <- xs do
              left = max(0, x - 1)

              MutableOperation.draw_rect!(copy, [255], left, 0, min(w, x + size + 1) - left, h,
                fill: true
              )
            end

            :ok
          end)

        {clean, grid}
    end
  end
end
