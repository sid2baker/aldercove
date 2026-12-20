defmodule Aldercove.Web.ExtractionView do
  use Phoenix.Component
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Medication.Plan
  alias Aldercove.Web.MedicationController

  def panel(assigns) do
    job = assigns.job
    page = job["next"]
    selection = Enum.at(job["pages"], page - 1)
    [x, y, w, h] = box = selection["crop"]
    draft = job["draft"] || []
    rows = Enum.reject(draft, & &1["header"])
    layout = job["layout"] || assigns.activity[:layout]

    uncertain =
      for row <- rows,
          cell <- row["cells"],
          cell["disputed"] == true or (is_number(cell["confidence"]) and cell["confidence"] < 75),
          do: cell["box"]

    assigns =
      assign(assigns,
        page: page,
        total: length(job["pages"]),
        draft: draft,
        rows: rows,
        saved: Plan.entries(assigns.plan),
        uncertain: uncertain,
        layout: layout,
        x: x,
        y: y,
        right: x + w,
        bottom: y + h,
        box: box,
        image: MedicationController.preview_url(assigns.plan.id, page, selection["view"], box)
      )

    ~H"""
    <div id="extraction" class="med-columns">
      <section>
        <h2>{gettext("Page %{page} of %{total}", page: @page, total: @total)}</h2>
        <div class="med-source" id={"source-#{@page}"}>
          <img src={@image} alt={gettext("Selected area")} />
          <svg viewBox={MedicationController.view_box(@box)} preserveAspectRatio="none" aria-hidden="true">
            <line :for={x <- @layout["columns"] || []} x1={x} x2={x} y1={@y} y2={@bottom}/>
            <line :for={y <- @layout["rows"] || []} x1={@x} x2={@right} y1={y} y2={y}/>
            <rect :for={[x,y,w,h] <- @uncertain} x={x} y={y} width={w} height={h}/>
            <rect :for={[x,y,w,h] <- [@activity[:box]]} :if={@busy} class="active-cell" x={x} y={y} width={w} height={h}/>
          </svg>
        </div>
        <p :if={@uncertain != []} class="legend">{gettext("Amber marks uncertain readings.")}</p>
      </section>
      <section class="activity">
        <h2 role="status">{status(@job["status"], @busy, @activity)}</h2>
        <progress :if={@busy && @activity[:stage] == :reading && @activity[:total]} value={@activity.index - 1} max={@activity.total}></progress>
        <progress :if={@busy && @activity[:stage] != :reading}></progress>

        <div class="controls">
          <button id="pause" :if={@busy} disabled={!!@job["status"]} phx-click="pause">{gettext("Pause")}</button>
          <button id="stop" :if={@busy} disabled={@job["status"] == "stopped"} class="secondary" phx-click="stop">{gettext("Stop")}</button>
          <button id="resume" :if={!@busy} phx-click="resume">{if @job["status"], do: gettext("Resume"), else: gettext("Retry page")}</button>
          <button id="edit-page" class="secondary" phx-click="manual">{gettext("Edit this page")}</button>
        </div>
        <small :if={@busy && !@job["status"]}>{gettext("Pause after this operation, or stop now and keep the last saved results.")}</small>
        <ul class="milestones">
          <li>{gettext("Image prepared")}</li>
          <li :if={@layout}>{gettext("Layout analyzed")}</li>
          <li :if={@draft != []}>{gettext("Text extracted · %{rows} rows × %{columns} columns", rows: length(@draft), columns: length(hd(@draft)["cells"]))}</li>
        </ul>
        <div :if={@rows != []}>
          <h3>{gettext("Text read on this page")}</h3>
          <ol><li :for={row <- @rows}>{row["text"]}</li></ol>
        </div>
        <details :if={@saved != []} open>
          <summary>{gettext("Saved entries · %{count}", count: length(@saved))}</summary>
          <ol><li :for={row <- @saved}>
            {row["fields"]["product"] || row["fields"]["active_ingredient"] || row["text"]} {row["fields"]["strength"]}
            <small :if={row["question"]}>{gettext("Check")}</small>
          </li></ol>
        </details>
        <small>{gettext("You can close this tab and reopen the case later.")}</small>
      </section>
    </div>
    """
  end

  defp status("paused", true, _), do: gettext("Pausing after this operation…")
  defp status("paused", false, _), do: gettext("Extraction paused")
  defp status("stopped", true, _), do: gettext("Stopping…")
  defp status("stopped", false, _), do: gettext("Extraction stopped")

  defp status(_, false, _),
    do: gettext("Extraction stopped on this page. Completed pages are saved.")

  defp status(_, _, %{stage: :detecting}), do: gettext("Finding rows and columns…")

  defp status(_, _, %{stage: :reading, index: index, total: total}),
    do: gettext("Reading cell %{index} of %{total}…", index: index, total: total)

  defp status(_, _, %{stage: :retry}), do: gettext("Checking an uncertain reading…")
  defp status(_, _, %{stage: :identifying}), do: gettext("Identifying medications…")

  defp status(_, _, %{stage: :model, count: n}),
    do: gettext("Local AI is checking entries · %{count}", count: n)

  defp status(_, _, %{stage: :searching}), do: gettext("Searching the local catalog…")
  defp status(_, _, _), do: gettext("Preparing the selected area…")
end
