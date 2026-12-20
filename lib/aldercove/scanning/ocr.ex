defmodule Aldercove.Scanning.OCR do
  @moduledoc "One local Image OCR pool per installed recognition mode."
  alias Image.OCR.{Pool, Tessdata}

  @modes [
    {"en", Aldercove.OCR, ["eng"]},
    {"de", Aldercove.OCR.German, ["deu"]},
    {"en+de", Aldercove.OCR.Mixed, ["eng", "deu"]}
  ]

  defp model_dir(models) do
    {:ok, path} = Tessdata.datapath()
    paths = if System.get_env("TESSDATA_PREFIX"), do: [path], else: [path, "/usr/share/tessdata"]

    Enum.find(paths, fn dir -> Enum.all?(models, &Tessdata.installed?(&1, datapath: dir)) end)
  end

  def pools do
    for {locale, name, models} <- @modes, dir = model_dir(models) do
      {Pool, name: name, locale: locale, datapath: dir, pool_size: 1, psm: :single_block}
    end
  end

  def languages do
    for {locale, name, _} <- @modes, Process.whereis(name), do: locale
  end

  def default(language) do
    configured = Application.get_env(:aldercove, :ocr_language)
    fallback = %{"eng" => "en", "deu" => "de", "eng+deu" => "en+de", "deu+eng" => "en+de"}
    available = languages()

    Enum.find(
      [language, Map.get(fallback, configured, configured), Gettext.get_locale() | available],
      &(&1 in available)
    )
  end

  # image_ocr 0.3 sets variables after Init, too late for Tesseract to load user words.
  def recognize(image, {language, dictionary}) do
    with {_, _, models} <- List.keyfind(@modes, language, 0),
         dir when is_binary(dir) <- model_dir(models),
         {:ok, png} <- Vix.Vips.Image.write_to_buffer(image, ".png[strip]"),
         {:ok, path} <- Plug.Upload.random_file("reread") do
      try do
        args = [
          "15",
          "tesseract",
          path,
          "stdout",
          "--tessdata-dir",
          dir,
          "-l",
          Enum.join(models, "+"),
          "--psm",
          "6",
          "--user-words",
          dictionary,
          "-c",
          "tessedit_create_tsv=1"
        ]

        with :ok <- File.chmod(path, 0o600),
             :ok <- File.write(path, png),
             {tsv, 0} <- System.cmd("timeout", args) do
          {:ok, words(tsv)}
        else
          {_, 124} -> {:error, :timeout}
          _ -> {:error, :unavailable}
        end
      after
        File.rm(path)
      end
    else
      _ -> {:error, :unavailable}
    end
  end

  def recognize(image, language) do
    with {_, name, _} <- List.keyfind(@modes, language, 0),
         pid when is_pid(pid) <- Process.whereis(name) do
      Pool.recognize(pid, image)
    else
      _ -> {:error, :language_unavailable}
    end
  end

  defp words(tsv) do
    for "5\t" <> line <- String.split(tsv, "\n"),
        [_, _, _, _, _, x, y, w, h, score, text] <- [String.split(line, "\t", parts: 11)],
        {confidence, ""} <- [Float.parse(score)] do
      [l, t, width, height] = Enum.map([x, y, w, h], &String.to_integer/1)
      %{text: text, confidence: confidence, bbox: {l, t, l + width, t + height}}
    end
  end
end
