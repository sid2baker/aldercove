defmodule Workspace.Icon do
  @moduledoc """
  Encode one square of browser-resized RGBA pixels as a PNG. The original
  file, metadata and user-supplied file names never reach storage.
  """

  @size 256
  @row_bytes @size * 4
  @bytes @size * @row_bytes

  def size, do: @size
  def byte_count, do: @bytes

  def encode(<<pixels::binary-size(@bytes)>>) do
    # PNG truecolour with alpha, 8 bits per channel, no row filters or interlacing.
    rows = for <<row::binary-size(@row_bytes) <- pixels>>, do: [0, row]

    png = [
      <<137, "PNG\r\n", 26, "\n">>,
      chunk("IHDR", <<@size::32, @size::32, 8, 6, 0, 0, 0>>),
      chunk("IDAT", :zlib.compress(rows)),
      chunk("IEND", "")
    ]

    {:ok, IO.iodata_to_binary(png)}
  end

  def encode(_), do: {:error, :invalid_image}

  defp chunk(type, data) do
    [<<byte_size(data)::32>>, type, data, <<:erlang.crc32([type, data])::32>>]
  end
end
