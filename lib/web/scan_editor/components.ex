defmodule Aldercove.Web.ScanEditor.Components do
  @moduledoc "Phoenix components for page previews, table lines and editable OCR results."
  use Phoenix.Component
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Scanning.{Adjustment, Document}
  alias Aldercove.Medication.Draft
  alias Aldercove.Web.{MedicationController, MedicationFields}
  alias Aldercove.Web.ScanEditor.{Pages, Recognition}

  defp language_name("en"), do: gettext("English")
  defp language_name("de"), do: gettext("German")
  defp language_name("en+de"), do: gettext("English + German")

  defp input_key(index, 0), do: to_string(index)
  defp input_key(index, col), do: "#{index}-#{col}"

  defp warning(%{"checked" => true}), do: nil
  defp warning(%{"edited" => true}), do: nil
  defp warning(%{"disputed" => true}), do: :check
  defp warning(%{"confidence" => score}) when is_number(score) and score < 50, do: :check
  defp warning(%{"confidence" => score}) when is_number(score) and score < 75, do: :underline
  defp warning(_), do: nil

  defp result_text(assigns) do
    assigns =
      assign(assigns,
        id: "item-" <> input_key(assigns.index, assigns.col),
        warning: warning(assigns.cell)
      )

    ~H"""
    <button
      type="button"
      class="reading"
      id={@id}
      data-page={@row["source"]["page"]}
      data-column={@col}
      aria-haspopup="dialog"
      title={gettext("Double-click or press Enter to edit")}
      disabled={@busy}
    >
      <span class={@warning == :underline && "ocr-uncertain"}>{if @cell["text"] == "", do: "—", else: @cell["text"]}</span>
      <small :if={@warning == :check} class="ocr-check">{gettext("Check")}</small>
      <small :for={key <- Draft.part_keys(@row, @col)}>{MedicationFields.label(key)} · {MedicationFields.display(
        key,
        @row["fields"][key]
      ) || "—"}</small>
    </button>
    """
  end

  attr(:plan_id, :string, required: true)
  attr(:result, :map, required: true)
  attr(:busy, :boolean, required: true)
  attr(:message, :string, default: nil)

  defp result_editor(assigns) do
    %{index: index, col: col, row: row} = assigns.result
    box = Draft.result_box(row, col)
    page = row["source"]["page"]
    view = Map.put(row["source"]["view"] || Adjustment.default(), "mode", "color")

    assigns =
      assign(assigns,
        row: row,
        cell: Enum.at(row["cells"] || [row], col),
        preview: box && MedicationController.preview_url(assigns.plan_id, page, view, box),
        key: input_key(index, col),
        parts: Draft.part_keys(row, col)
      )

    ~H"""
    <dialog
      id="result-editor"
      aria-labelledby="result-title"
      phx-hook="EditorDialog"
      data-cancel="cancel_result"
      data-return={"#item-#{@key}"}
      phx-mounted={Phoenix.LiveView.JS.ignore_attributes("open")}
    >
      <h2 id="result-title">{gettext("Edit entry")}</h2>
      <img :if={@preview} src={@preview} alt={gettext("Original image section")} />
      <form id="edit-reading" phx-submit="save_result" aria-busy={to_string(@busy)} phx-auto-recover="ignore">
        <fieldset disabled={@busy}>
          <small :if={!@cell["choices"] && is_number(@cell["confidence"]) && !@cell["edited"]} class="ocr-score">
            {gettext("Lowest word confidence: %{score}/100", score: floor(@cell["confidence"]))}
            <span :if={@cell["disputed"]}>{gettext("The OCR models disagree.")}</span>
          </small>
          <div :if={@cell["choices"]} class="ocr-choices">
            <small>{gettext("The OCR models disagree.")} {gettext("Select a reading to edit it.")}</small>
            <button
              :for={choice <- @cell["choices"]}
              type="button"
              class="ocr-choice"
              value={choice["text"]}
            >
              <strong>{choice["text"]}</strong>
              <small>{language_name(choice["language"])} · {floor(choice["confidence"])}/100</small>
            </button>
          </div>
          <label for="reading-text">{gettext("Text")}</label>
          <textarea
            id="reading-text"
            name="text"
            rows="3"
            maxlength="2000"
            autocomplete="off"
            autofocus
            phx-update="ignore"
          >{@cell["text"]}</textarea>
          <small :if={@result.original}>{gettext("Original OCR")} · {@result.original}</small>
          <label :for={key <- @parts}>
            {MedicationFields.label(key)}
            <MedicationFields.editor field={key} name={"parts[#{key}]"} value={@row["fields"][key]} />
          </label>
          <details class="learn-name">
            <summary>{gettext("Add a medication name to the dictionary")}</summary>
            <label>
              {gettext("Verified name")}
              <input name="learn_name" maxlength="80" autocomplete="off" />
            </label>
            <small>{gettext("One word only. Save adds it to the shared dictionary for future rereads.")}</small>
          </details>
        </fieldset>
        <p :if={@message} role="alert">{@message}</p>
        <footer>
          <button
            :if={@preview}
            type="button"
            class="reread"
            phx-click="reread"
            disabled={@busy}
            aria-live="polite"
          >
            <span aria-hidden={to_string(@busy)}>{gettext("Read again")}</span>
            <span aria-hidden={to_string(!@busy)}>{gettext("Reading…")}</span>
          </button>
          <button type="button" class="secondary" phx-click="cancel_result" disabled={@busy}>{gettext("Cancel")}</button>
          <button type="submit" disabled={@busy}>{gettext("Save")}</button>
        </footer>
      </form>
    </dialog>
    """
  end

  defp first_row?(items, item, index) do
    !item["crop_id"] || index == 0 || Enum.at(items, index - 1)["crop_id"] != item["crop_id"]
  end

  defp paper(assigns) do
    assigns = assign(assigns, selected: assigns.number == assigns.page, page: assigns.number)

    crop = get_in(assigns.crops, [assigns.page, :rect])
    bounds = crop || Pages.whole()
    active = assigns.crops[assigns.page]
    preview = if assigns.stage == "scan" && crop && crop != Pages.whole(), do: Pages.box(crop)

    assigns =
      assign(assigns,
        optimizing: Pages.optimizing?(assigns),
        active: active,
        preview: preview,
        view: Pages.current(assigns),
        layout:
          if(assigns.modal, do: assigns.draft_layout, else: Recognition.page_layout(assigns)),
        prefix: if(assigns.modal, do: "edit-", else: ""),
        crop: crop,
        bounds: bounds
      )

    ~H"""
    <div id={"#{@prefix}preview-#{@page}"} class="scan-preview">
      <div :if={!@modal && @stage == "scan" && @active && !@active.pending} class="preview-actions">
        <strong>{gettext("Page %{number}", number: @page)}</strong>
        <button
          type="button"
          phx-click="edit_lines"
          phx-value-number={@page}
          aria-haspopup="dialog"
          disabled={@busy || @optimizing}
        >{gettext("Edit")}</button>
      </div>
      <p :if={@failed && @selected} role="status">{gettext("Could not open this scan.")}</p>
      <div
        :if={!@failed || !@selected}
        data-stage={@stage}
        data-optimizing={to_string(@optimizing)}
        data-tool={if @modal, do: @tool, else: "read"}
        data-revision={@revision}
        id={"#{@prefix}paper-#{@plan.id}-#{@page}-#{@revision}-#{:erlang.phash2(@preview)}"}
        data-url={MedicationController.preview_url(@plan.id, @page, @view, @preview)}
        phx-hook="Paper"
        data-id={@plan.id}
        data-page={@page}
      >
        <div class="page-window">
          <div class="page-image">
            <canvas
              id={"#{@prefix}canvas-#{@plan.id}-#{@page}-#{@revision}"}
              phx-update="ignore"
              aria-label={gettext("Scanned page")}
            ></canvas>
            <svg
              :if={@pages}
              viewBox={MedicationController.view_box(@preview)}
              preserveAspectRatio="none"
              aria-hidden="true"
            >
              <path
                :if={@stage == "crop" && @crop}
                class="crop-mask"
                fill-rule="evenodd"
                d={"M0 0H1V1H0Z M#{@crop["left"]} #{@crop["top"]}H#{@crop["right"]}V#{@crop["bottom"]}H#{@crop["left"]}Z"}
              />
              <rect
                :if={@stage != "image" && @crop}
                class="crop-outline"
                x={@crop["left"]}
                y={@crop["top"]}
                width={@crop["right"] - @crop["left"]}
                height={@crop["bottom"] - @crop["top"]}
              />
              <line
                :for={y <- @layout.lines["rows"]}
                :if={@stage == "scan" && @crop}
                class="separator"
                data-axis="rows"
                x1={@bounds["left"]}
                x2={@bounds["right"]}
                y1={y}
                y2={y}
              />
              <line
                :for={x <- @layout.lines["columns"]}
                :if={@stage == "scan" && @crop}
                class="separator"
                data-axis="columns"
                x1={x}
                x2={x}
                y1={@bounds["top"]}
                y2={@bounds["bottom"]}
              />
              <%= for {item,index} <- Enum.with_index(@items), !@modal, @stage=="scan", item["source"]["page"]==@page, !item["crop"] || (@active && item["crop_id"]==@active.id),
                    {%{"box"=>[x,y,w,h]},col} <- Enum.with_index(item["cells"] || [item["source"]]) do %>
                <rect data-item={"item-#{input_key(index,col)}"} x={x} y={y} width={w} height={h} />
              <% end %>
            </svg>
            <button
              :for={{axis, position, index} <- line_buttons(@modal, @layout.lines)}
              id={"remove-#{axis}-#{position}"}
              type="button"
              class="remove-line"
              phx-click="remove_line"
              phx-value-axis={axis}
              phx-value-position={position}
              aria-label={
                if axis == "rows",
                  do: gettext("Remove row line %{number}", number: index),
                  else: gettext("Remove column line %{number}", number: index)
              }
              title={gettext("Remove line")}
            >×</button>
            <div :if={@stage == "crop" && @crop && @tool == "read" && !@busy && !@optimizing} class="crop-frame">
              <span :for={edge <- ~w(n e s w nw ne sw se move)} data-edge={edge} aria-hidden="true"></span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp field_picker(assigns) do
    label =
      case assigns.current do
        nil when assigns.slot > 0 -> gettext("+ Add field")
        nil -> gettext("Unassigned")
        key -> MedicationFields.label(key)
      end

    assigns =
      assign(assigns, label: label, id: "map-#{assigns.index}-#{assigns.col}-#{assigns.slot}")

    ~H"""
    <button
      type="button"
      class="map-column"
      id={@id}
      popovertarget={@id <> "-options"}
      disabled={@busy}
      aria-label={gettext("Column %{number}, field %{slot}", number: @col + 1, slot: @slot + 1) <> " · " <> @label}
    >{@label}</button>
    <div popover="auto" id={@id <> "-options"} class="field-options" role="group" aria-labelledby={@id}>
      <button
        :for={{key, label} <- MedicationFields.options()}
        :if={key != "ignore" || @allow_ignore}
        type="button"
        popovertarget={@id <> "-options"}
        popovertargetaction="hide"
        phx-click="map_column"
        phx-value-row={@index}
        phx-value-column={@col}
        phx-value-slot={@slot}
        phx-value-field={key || ""}
        disabled={@busy || (key in Draft.keys() && key != @current && key in @assigned)}
        aria-pressed={to_string(key == @current)}
      >{label}</button>
    </div>
    """
  end

  attr(:items, :list, required: true)
  attr(:pages, :integer, required: true)
  attr(:busy, :boolean, required: true)

  attr(:interrupted, :boolean, required: true)

  defp results(assigns) do
    ~H"""
    <form id="review-lines" phx-submit="save" aria-busy={to_string(@busy)}>
      <div class="review-heading">
        <h2>{gettext("Review items")}</h2>
        <button
          type="button"
          id="clear-all"
          phx-click="clear_all"
          data-confirm={gettext("Clear all items and highlights from this scan?")}
          disabled={@busy or @items == [Document.manual("")]}
        >{gettext("Clear all")}</button>
      </div>
      <ol id="items">
        <li
          :for={{item, index} <- Enum.with_index(@items)}
          class={item["header"] && "detected-heading"}
          data-index={index}
          data-crop={item["crop"] && item["crop_id"]}
        >
          <% first = item["cells"] && first_row?(@items, item, index) %>
          <% assigned = if first, do: Enum.flat_map(item["cells"], &Draft.attributes/1) %>
          <div :if={first} class="column-controls">
            <strong :if={@pages && @pages > 1}>{gettext("Page %{number}", number: item["source"]["page"])}</strong>
            <small>{gettext("Assign columns for this crop")}</small>
            <small :if={item["header"]}>{gettext("Column headings · skipped in review")}</small>
          </div>
          <div class="item-row">
            <div :if={item["cells"]} class="row-cells">
              <div :for={{cell, col} <- Enum.with_index(item["cells"])} class="read-cell">
                <% keys = Draft.attributes(cell) %>
                <%= if first do %>
                  <.field_picker
                    :for={{current, slot} <- Enum.with_index(if keys == ["ignore"], do: keys, else: keys ++ [nil])}
                    index={index}
                    col={col}
                    slot={slot}
                    current={current}
                    assigned={assigned}
                    allow_ignore={slot == 0 && length(keys) <= 1}
                    busy={@busy}
                  />
                <% else %>
                  <small>{MedicationFields.labels(cell)}{if keys == [], do: " #{col + 1}"}</small>
                <% end %>
                <.result_text row={item} cell={cell} col={col} index={index} busy={@busy} />
              </div>
            </div>
            <.result_text :if={!item["cells"]} row={item} cell={item} col={0} index={index} busy={@busy} />
            <button
              type="button"
              class="remove"
              phx-click="remove"
              phx-value-index={index}
              aria-label={gettext("Remove item %{number}", number: index + 1)}
              disabled={@busy}
            >×</button>
          </div>
        </li>
      </ol>
      <button type="button" class="add" phx-click="add" disabled={@busy}>{gettext("Add item")}</button>
      <button type="submit" disabled={@busy}>{if @interrupted, do: gettext("Save page and continue"), else: gettext("Review entries")}</button>
    </form>
    """
  end

  defp line_buttons(false, _), do: []

  defp line_buttons(true, lines) do
    for axis <- ~w(rows columns),
        {value, index} <- Enum.with_index(lines[axis], 1),
        do: {axis, value, index}
  end

  defp line_editor(assigns) do
    ~H"""
    <dialog
      id="line-editor"
      data-page={@page}
      aria-labelledby="line-title"
      phx-hook="EditorDialog"
      data-cancel="cancel_lines"
      data-return={"#preview-#{@page} [phx-click=edit_lines]"}
      phx-mounted={Phoenix.LiveView.JS.ignore_attributes("open")}
    >
      <div class="layout-tools">
        <h2 id="line-title">{gettext("Adjust table lines")} · {gettext("Page %{number}", number: @page)}</h2>
        <div role="group" aria-label={gettext("Page layout")}>
          <button
            :for={
              {tool, label} <- [
                {"rows", gettext("Row")},
                {"columns", gettext("Column")}
              ]
            }
            type="button"
            disabled={@busy}
            phx-click="layout_tool"
            phx-value-tool={tool}
            aria-pressed={to_string(@tool == tool)}
          >{label}</button>
          <button type="button" disabled={@busy} phx-click="reset_lines">{gettext("Detect lines")}</button>
          <button type="button" disabled={@busy} phx-click="clear_lines">{gettext("Clear lines")}</button>
        </div>
        <form
          :if={Enum.any?(@draft_layout.candidates["rows"], fn [_, level] -> level > 0 end)}
          id="spacing"
          phx-change="spacing"
          phx-auto-recover="ignore"
        >
          <label>
            {gettext("Gap sensitivity")} <output>{@draft_layout.spacing}</output>
            <input
              type="range"
              min="0"
              max="100"
              step="5"
              name="spacing"
              value={@draft_layout.spacing}
              disabled={@busy}
              phx-debounce="180"
            />
          </label>
        </form>
        <small>{gettext("Click to add a line. Drag to move it. Use × to remove it.")}</small>
        <p :if={@message} role="alert">{@message}</p>
      </div>
      <.paper {assigns} number={@page} modal={true} />
      <footer>
        <button type="button" class="secondary" phx-click="cancel_lines">{gettext("Cancel")}</button>
        <button
          type="button"
          phx-click="apply_lines"
          disabled={@failed}
          data-confirm={
            if !@words_by_page[@page] && @draft_layout.lines != Recognition.page_layout(assigns).lines,
              do: gettext("Replace the entries from this crop with a new reading?")
          }
        >
          {gettext("Apply")}
        </button>
      </footer>
    </dialog>
    """
  end

  defp replace_prompt(%{extraction: nil}),
    do:
      gettext(
        "Replace scanned entries and their corrections on all pages? Manually added entries will be kept."
      )

  defp replace_prompt(_), do: gettext("Replace the entries from this crop with a new reading?")

  def editor(assigns) do
    active = assigns.crops[assigns.page]

    pages =
      if assigns.stage == "scan",
        do: Enum.sort(Enum.uniq([assigns.page | Map.keys(assigns.crops)])),
        else: [assigns.page]

    assigns =
      assign(assigns,
        # A modal reread locks server events but leaves the background visually unchanged.
        result_busy: assigns.busy && !is_nil(assigns.result),
        busy: assigns.busy && is_nil(assigns.result),
        visible_pages: pages,
        next_page: if(!assigns.plan.extraction, do: Pages.next_unprepared(assigns)),
        optimizing: Pages.optimizing?(assigns),
        active: active,
        crop: active && active.rect,
        replacing: Enum.any?(assigns.items, &Draft.scanned?/1),
        has_items: assigns.items != [Document.manual("")],
        view: Pages.current(assigns)
      )

    ~H"""
    <div
      id="review"
      data-hidden={to_string(@stage == "scan" && @hide_images)}
      phx-hook="Review"
      data-page={@page}
      data-stage={@stage}
      data-busy={to_string(@busy)}
      data-crop={@active && @active.id}
    >
      <section class="sheet">
        <div :if={!@plan.extraction && @stage != "scan" && @pages && @pages > 1} class="pager">
          <button disabled={@busy or @page == 1} phx-click="page" phx-value-number={@page - 1}>← {gettext(
            "Previous"
          )}</button>
          <span>{@page} / {@pages}</span>
          <button disabled={@busy or @page == @pages} phx-click="page" phx-value-number={@page + 1}>{gettext(
            "Next"
          )} →</button>
        </div>
        <.paper :for={number <- @visible_pages} {assigns} number={number} modal={false} />
        <.line_editor :if={@draft_layout} {assigns} />
      </section>
      <div
        :if={@stage == "scan"}
        id="scan-divider"
        role="separator"
        aria-orientation="vertical"
        aria-label={gettext("Image width")}
        tabindex="0"
        aria-valuemin="20"
        aria-valuemax="80"
        aria-valuenow="50"
      >
      </div>
      <section class="scan-panel">
        <button :if={@plan.extraction} type="button" class="plain" phx-click="back_to_progress" disabled={@busy}>{gettext("Discard edits and return")}</button>
        <nav :if={@advanced} class="scan-steps" aria-label={gettext("Scan steps")}>
          <button
            :for={
              {step, n, label} <- [
                {"image", 1, gettext("Image")},
                {"crop", 2, gettext("Crop")},
                {"scan", 3, gettext("Scan")}
              ]
            }
            type="button"
            phx-click="stage"
            phx-value-step={step}
            aria-current={if @stage == step, do: "step"}
            disabled={@busy || (step == "crop" && (@optimizing || !@aspect)) || (step == "scan" && !@has_items)}
          >
            <span>{n}</span>{label}
          </button>
        </nav>
        <p :for={{number, error} <- Enum.sort(@scan_errors)} role="status">
          {gettext("Page %{number}", number: number)} · {error}
        </p>
        <p :if={@optimizing} role="status">{gettext("Straightening and optimizing page…")}</p>
        <p :if={!@result && !@draft_layout && (@busy || @message)} role="status">
          {cond do
            @scan_queue -> gettext("Scanning page %{page} of %{total}…", page: @page, total: @pages)
            @busy -> gettext("Reading…")
            true -> @message
          end}
        </p>
        <div :if={@stage == "image"} class="adjustments">
          <h2>{gettext("Straighten and enhance")}</h2>
          <fieldset disabled={@busy or @optimizing or is_nil(@aspect)}>
            <button type="button" phx-click="turn" phx-value-step="-1" aria-label={gettext("Rotate left")}>↶ 90°</button>
            <button type="button" phx-click="turn" phx-value-step="1" aria-label={gettext("Rotate right")}>↷ 90°</button>
            <button type="button" phx-click="reset_page">{gettext("Reset page")}</button>
            <form id={"page-options-#{@page}"} phx-change="adjust" phx-auto-recover="ignore">
              <label>
                {gettext("Fine rotation")} <output>{@view["tilt"] / 10}°</output>
                <input
                  type="range"
                  min="-450"
                  max="450"
                  step="1"
                  name="tilt"
                  value={@view["tilt"]}
                  phx-debounce="120"
                />
              </label>
              <select name="mode" aria-label={gettext("Color mode")}>
                <option
                  :for={
                    {value, label} <- [
                      {"auto", gettext("Automatic contrast")},
                      {"color", gettext("Color")},
                      {"gray", gettext("Grayscale")},
                      {"bw", gettext("Black and white")}
                    ]
                  }
                  value={value}
                  selected={value == @view["mode"]}
                >
                  {label}
                </option>
              </select>
              <label hidden={@view["mode"] != "bw"}>
                {gettext("Threshold")} <output>{@view["threshold"]}</output>
                <input
                  type="range"
                  min="1"
                  max="254"
                  name="threshold"
                  value={@view["threshold"]}
                  phx-debounce="120"
                />
              </label>
            </form>
          </fieldset>
          <div class="scan-actions">
            <button class="secondary" type="button" phx-click="straighten" disabled={@optimizing || !@aspect}>{gettext(
              "Optimize automatically"
            )}</button>
            <button type="button" phx-click="stage" phx-value-step="crop" disabled={@optimizing || !@aspect}>{gettext(
              "Continue to crop"
            )} →</button>
          </div>
          <button
            :if={Enum.any?(@items, &(&1["source"]["page"] == @page && &1["source"]["box"]))}
            class="plain"
            type="button"
            phx-click="rescan_page"
            disabled={@optimizing || !@aspect}
            data-confirm={
              gettext(
                "Clear the extracted rows on this page and optimize the original again? Other pages and manual entries will stay."
              )
            }
          >{gettext("Prepare page again")}</button>
        </div>
        <div :if={@stage == "crop"} class="crop-tools">
          <h2>{gettext("Select an area")}</h2>
          <p>{gettext("Drag around the medication list or keep the whole page.")}</p>
          <form :if={@advanced} id="ocr-options" phx-change="ocr_options" phx-auto-recover="ignore">
            <label for="ocr-language">{gettext("Recognition language")}</label>
            <select id="ocr-language" name="language" disabled={@busy}>
              <option :for={language <- @languages} value={language} selected={@ocr_language == language}>
                {language_name(language)}
              </option>
            </select>
          </form>
          <div class="scan-actions">
            <button
              type="button"
              phx-click={if @advanced || @next_page, do: "read_crop", else: "extract"}
              disabled={@busy || @optimizing || !@crop || !@aspect || @failed || (!@next_page && !!@preparing)}
              data-confirm={
                if !@next_page && @replacing, do: replace_prompt(@plan)
              }
            >
              {cond do
                @next_page -> gettext("Next page") <> " →"
                @plan.extraction -> gettext("Read this page")
                !@advanced -> gettext("Extract medication")
                @replacing && @pages > 1 -> gettext("Rescan all pages")
                @replacing -> gettext("Scan again")
                @pages > 1 -> gettext("Scan all pages")
                true -> gettext("Scan")
              end}
            </button>
          </div>
        </div>
        <button :if={!@advanced} class="plain" phx-click="advanced" disabled={@busy}>{gettext("Advanced editor")}</button>
        <button
          :if={@stage != "scan" && !@has_items}
          class="plain"
          phx-click="stage"
          phx-value-step="scan"
          disabled={@busy}
        >{gettext("Enter manually")}</button>
        <div :if={@stage == "scan"} class="scan-options">
          <button
            type="button"
            class="plain"
            phx-click="toggle_images"
            disabled={@busy}
            aria-expanded={to_string(!@hide_images)}
          >
            {if @hide_images, do: gettext("Show images"), else: gettext("Hide images")}
          </button>
          <button
            :if={@pages && (@replacing || map_size(@scan_errors) > 0 || (@active && !@active.pending))}
            class="secondary"
            type="button"
            phx-click="read_crop"
            disabled={@busy || !!@preparing}
            data-confirm={
              if @replacing, do: replace_prompt(@plan)
            }
          >
            {if !@plan.extraction && @pages > 1, do: gettext("Rescan all pages"), else: gettext("Scan again")}
          </button>
        </div>
        <.result_editor :if={@result} plan_id={@plan.id} result={@result} busy={@result_busy} message={@message} />
        <.results interrupted={!!@plan.extraction} :if={@stage == "scan"} items={@items} pages={@pages} busy={@busy} />
      </section>
    </div>
    """
  end
end
