defmodule Workspace.Branding.Preset do
  @moduledoc "Read public branding from a deployment-owned directory outside the web root."
  alias Workspace.Branding

  @slug ~r/\A[a-z0-9][a-z0-9_-]{0,62}\z/
  @max_config_bytes 16_384
  @max_logo_bytes 1_048_576

  def load!(preset, root \\ "presets") do
    directory = Path.join(root, preset)

    unless Regex.match?(@slug, preset) and
             match?({:ok, %{type: :directory}}, File.lstat(directory)) do
      invalid!("Check the preset folder name and permissions.")
    end

    settings = settings!(Path.join(directory, "preset.json"))

    case logo(Path.join(directory, "logo.png")) do
      {:ok, logo} -> Map.put(settings, :logo, logo)
      :error -> invalid!("Use a square logo.png up to 1024 pixels and 1 MiB.")
    end
  end

  defp settings!(path) do
    with {:ok, json} <- read(path, @max_config_bytes),
         {:ok, config} when is_map(config) <- Jason.decode(json),
         [] <- Map.keys(config) -- ["$schema", "name"],
         true <- is_binary(Map.get(config, "$schema", "")),
         {:ok, name} <- Branding.normalize_name(config["name"]) do
      %{name: name}
    else
      {:error, %Jason.DecodeError{position: pos}} ->
        invalid!("Invalid JSON in preset.json at byte offset #{pos}.")

      [_ | _] ->
        invalid!("Unknown field in preset.json. Check preset.schema.json.")

      false ->
        invalid!("Use a string for $schema in preset.json or omit it.")

      {:error, :invalid_name} ->
        invalid!("Set name in preset.json to a single line of 1 to 80 characters.")

      _ ->
        invalid!("Provide a readable preset.json with a JSON object up to 16 KiB.")
    end
  end

  defp invalid!(reason), do: raise("Invalid APP_PRESET. " <> reason)

  defp logo(path) do
    case read(path, @max_logo_bytes) do
      {:error, :enoent} ->
        {:ok, nil}

      {:ok, <<137, "PNG\r\n", 26, "\n", chunks::binary>> = png} ->
        with <<13::32, "IHDR", side::32, side::32, _::binary>> when side in 1..1024 <- chunks,
             true <- valid_chunks?(chunks, false) do
          {:ok, png}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  # Verify chunk boundaries and checksums without decompressing the preset.
  defp valid_chunks?(<<0::32, "IEND", 0xAE426082::32>>, has_pixels), do: has_pixels

  defp valid_chunks?(
         <<size::32, type::binary-size(4), data::binary-size(size), crc::32, rest::binary>>,
         has_pixels
       )
       when type != "IEND" do
    :erlang.crc32([type, data]) == crc and
      valid_chunks?(rest, has_pixels or (type == "IDAT" and size > 0))
  end

  defp valid_chunks?(_, _), do: false

  # Never follow links to files outside the preset or publish their contents.
  defp read(path, limit) do
    with {:ok, %{type: :regular, size: size}} when size <= limit <- File.lstat(path) do
      File.read(path)
    else
      {:error, reason} -> {:error, reason}
      _ -> :error
    end
  end
end
