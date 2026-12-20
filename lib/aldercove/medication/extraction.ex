defmodule Aldercove.Medication.Extraction do
  @moduledoc "One authorized, restartable page. Only the checkpoint changes the case."
  use Jido.Flow, name: "medication_extraction"
  alias Aldercove.Medication
  alias Medication.{Catalog, Draft, ExtractionAgent, LocalModel, Plan, Recognize, Progress}
  alias Aldercove.Scanning.{Adjustment, Document, OCR, Page}

  flow do
    step "read", request <- input(:request) do
      prepare(request)
    end

    step "propose", data <- result("read") do
      Progress.track(data.key, fn report ->
        rows = if data.proposed, do: data.rows, else: propose(data.rows, report)
        {:ok, %{rows: rows, version: data.version}}
      end)
    end

    output(result("propose"))
  end

  def valid?(pages, language) do
    language in OCR.languages() and
      Enum.all?(pages, fn
        %{"crop" => box, "view" => view} = page when map_size(page) == 2 ->
          Document.valid_source?(%{"page" => 1, "box" => box}) and Adjustment.valid?(view)

        _ ->
          false
      end)
  end

  def advance(id, version, actor) do
    with {:ok, %Plan{version: ^version} = plan} <-
           Medication.get_plan(id, actor: actor, load: [:images]),
         %{"next" => page, "language" => language} = job <- Plan.extraction(plan),
         nil <- job["status"],
         request = %{
           plan: plan,
           actor: actor,
           page: page,
           job: job,
           selection: Enum.at(job["pages"], page - 1),
           language: language
         },
         {:ok, %{rows: rows, version: read_version}} <- run(%{request: request}, %{}),
         {:ok, updated} <- save(id, read_version, rows, %{}, actor) do
      {:ok,
       if(updated.extraction && !Plan.extraction(updated)["status"], do: "next", else: "done")}
    else
      _ -> {:error, "page could not be processed"}
    end
  end

  # A pause can arrive while a stage is finishing. A stop or any other edit invalidates its result.
  defp save(id, version, rows, attrs, actor) do
    with {:ok, plan} <- Medication.get_plan(id, actor: actor),
         %{} = job <- Plan.extraction(plan),
         true <-
           plan.version == version or (plan.version == version + 1 and job["status"] == "paused") do
      Medication.checkpoint(plan, rows, attrs, actor: actor)
    else
      _ -> {:error, :interrupted}
    end
  end

  defp prepare(%{actor: actor, plan: plan, job: %{"draft" => rows} = job}) do
    {:ok,
     %{
       rows: rows,
       key: {plan.id, plan.version, actor},
       version: plan.version,
       proposed: job["proposed"]
     }}
  end

  defp prepare(%{plan: plan, actor: actor, job: job, page: page} = request) do
    Progress.track({plan.id, plan.version, actor}, fn report ->
      report.(:loading)

      with {:ok, image, count} <- Plan.page(plan, page),
           true <- count == length(job["pages"]),
           {:ok, rows, layout} <- read(Map.put(request, :image, image), report),
           {:ok, saved} <- save(plan.id, plan.version, rows, %{layout: layout}, actor) do
        ExtractionAgent.notify(plan.id, :changed)

        if Plan.extraction(saved)["status"] do
          {:error, :paused}
        else
          {:ok,
           %{
             rows: rows,
             key: {plan.id, saved.version, actor},
             version: saved.version,
             proposed: false
           }}
        end
      else
        _ -> {:error, :unreadable}
      end
    end)
  end

  defp read(%{image: image, page: page, language: language, selection: selection}, report) do
    %{"crop" => box, "view" => view} = selection

    rect =
      Map.merge(rect(box), %{
        "view" => view,
        "language" => language,
        "crop" => true,
        "return_words" => true
      })

    report.(:detecting)

    with {:ok, [%{"words" => [_ | _]} = data]} <-
           Page.recognize_image(image, page, Map.put(rect, :progress, report)) do
      rows = Recognize.cropped_rows(data, page, nil, Ecto.UUID.generate(), box, view)
      layout = Aldercove.Scanning.Layout.select(data["candidates"], 50)
      {:ok, retry_uncertain(rows, image, page, rect, report), layout}
    else
      _ -> {:error, :unreadable}
    end
  end

  def rect([x, y, w, h]),
    do: %{"left" => x, "top" => y, "right" => min(x + w, 1), "bottom" => min(y + h, 1)}

  # Retry the weakest cell once per page. Never overwrite the first reading.
  defp retry_uncertain(rows, image, page, crop, report) do
    candidates =
      for {row, i} <- Enum.with_index(rows),
          !row["header"],
          {cell, j} <- Enum.with_index(row["cells"]),
          uncertain?(cell),
          do: {cell["confidence"], i, j, cell}

    with {_, i, j, cell} <- Enum.min(candidates, fn -> nil end),
         :ok <- report.({:retry, cell["box"]}),
         area =
           Map.merge(rect(cell["box"]), %{
             "single" => true,
             "snap" => false,
             "table_crop" => crop,
             "language" => crop["language"],
             "view" => crop["view"]
           }),
         {:ok, [line]} <- Page.recognize_image(image, page, Recognize.with_dictionary(area)),
         true <- line["text"] != cell["text"] do
      put_in(rows, [Access.at(i), "cells", Access.at(j), "alternative"], line["text"])
    else
      _ -> rows
    end
  end

  defp uncertain?(cell),
    do: cell["disputed"] == true or (is_number(cell["confidence"]) and cell["confidence"] < 75)

  def propose(rows, report \\ fn _ -> :ok end) do
    report.(:identifying)
    rows = rows |> Enum.map(&Draft.describe/1) |> LocalModel.suggest(report)
    report.(:searching)

    Enum.map(rows, fn
      %{"header" => true} = row ->
        row

      row ->
        fields = row["fields"] || %{}
        matches = Catalog.search(fields)

        question =
          cond do
            row["model_fields"] != nil -> "model"
            Enum.any?(row["cells"], &uncertain?/1) -> "ocr"
            !fields["product"] && !fields["active_ingredient"] -> "name"
            !Draft.complete?(fields) -> "dose"
            matches != [] && (length(matches) > 1 || hd(matches).conflicts != []) -> "package"
            true -> nil
          end

        Map.merge(row, %{"assisted" => true, "question" => question})
    end)
  end
end
