defmodule Aldercove.Medication.Dictionary do
  @moduledoc "Shared Tesseract vocabulary. Only explicitly verified, single names belong here."
  def path, do: Application.get_env(:aldercove, :medication_words, "data/medications.txt")

  def remember(name) do
    :global.trans({__MODULE__, self()}, fn -> append(path(), name) end, [node()])
  end

  defp append(path, name) do
    key = String.downcase(name)

    with :ok <- File.touch(path),
         :ok <- File.chmod(path, 0o600),
         {:ok, words} <- File.read(path) do
      if Enum.any?(String.split(words, "\n"), &(String.downcase(String.trim(&1)) == key)) do
        :ok
      else
        prefix = if words == "" or String.ends_with?(words, "\n"), do: "", else: "\n"
        File.write(path, [prefix, name, "\n"], [:append])
      end
    end
  end
end
