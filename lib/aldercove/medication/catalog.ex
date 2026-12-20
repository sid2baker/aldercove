defmodule Aldercove.Medication.Catalog do
  @moduledoc "Rank local package candidates. Selection always belongs to the reviewer."
  def search(query, path \\ "data/medications.tsv")
  def search(query, path) when is_binary(query), do: search(%{"query" => query}, path)

  def search(fields, path) do
    query = String.trim(fields["query"] || "")
    fields = Aldercove.Medication.Draft.clean(fields)
    pzn = if Regex.match?(~r/^[0-9]{8}$/, query), do: query, else: fields["pzn"]

    identifiers = Map.values(Map.take(fields, ~w(product active_ingredient description)))
    names = if query == "" or query in identifiers or query == pzn, do: identifiers, else: [query]

    terms = names |> Enum.map(&term/1) |> Enum.filter(&(String.length(&1) >= 3))

    if terms == [] and !pzn do
      []
    else
      path
      |> File.stream!()
      |> Stream.map(&String.split(String.trim_trailing(&1, "\n"), "\t"))
      |> Stream.flat_map(fn
        [id, label, size | extra] ->
          details =
            Map.new(Enum.zip(~w(active_ingredient strength form), extra))
            |> Map.put("package_size", String.trim(size))

          exact = id == pzn

          score =
            for a <- terms, b <- [label, details["active_ingredient"]], b, reduce: 0.0 do
              best -> max(best, String.jaro_distance(a, term(b)))
            end

          if exact or score >= 0.85 do
            checks =
              for key <- ~w(active_ingredient strength form package_size),
                  fields[key],
                  do: {key, compare(key, fields[key], details[key], label)}

            conflicts = for {key, :different} <- checks, do: key
            conflicts = if pzn && !exact, do: ["pzn" | conflicts], else: conflicts

            rank =
              {exact, conflicts == [], Enum.count(checks, &(elem(&1, 1) == :same)), score,
               String.trim(size) == "N3"}

            [
              {rank,
               %{
                 product: label,
                 package: "#{label} · #{String.trim(size)} · PZN #{id}",
                 pzn: id,
                 size: String.trim(size),
                 conflicts: conflicts
               }}
            ]
          else
            []
          end

        _ ->
          []
      end)
      |> Enum.sort_by(&elem(&1, 0), :desc)
      |> Enum.take(10)
      |> Enum.map(&elem(&1, 1))
    end
  rescue
    File.Error -> []
    ArgumentError -> []
  end

  defp term(text), do: text |> String.downcase() |> String.split() |> List.first("")

  defp normalize(text),
    do: text |> String.downcase() |> String.replace(",", ".") |> String.replace(~r/\s+/u, "")

  defp compare("strength", value, nil, label) do
    case Regex.run(~r/\b\d+(?:[.,]\d+)?\s*(?:mg|µg|mcg|g|ml)\b/iu, label) do
      [found] -> compare("strength", value, found, label)
      _ -> :unknown
    end
  end

  defp compare("form", value, nil, label) do
    if normalize(value) in Enum.map(String.split(label), &normalize/1), do: :same, else: :unknown
  end

  defp compare(_, _, missing, _) when missing in [nil, ""], do: :unknown

  defp compare(_, value, other, _),
    do: if(normalize(value) == normalize(other), do: :same, else: :different)
end
