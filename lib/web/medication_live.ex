defmodule Aldercove.Web.MedicationLive do
  use Phoenix.LiveView
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Medication
  alias Aldercove.Medication.{Catalog, Draft, ExtractionAgent, Plan, Progress}
  alias Aldercove.Web.ScanEditor.Pages
  alias Aldercove.Web.MedicationFields, as: Fields
  alias Aldercove.Scanning
  alias Aldercove.Scanning.Document
  alias Aldercove.Web.{Applications, Layout, MedicationController, ScanEditor}

  @path "/workspace/medication"

  def mount(params, _, socket) do
    if connected?(socket), do: Phoenix.PubSub.subscribe(Aldercove.PubSub, "scans")
    {name, _} = Layout.brand()

    socket =
      assign(socket,
        name: name,
        message: nil,
        busy: false,
        plan: nil,
        path: @path,
        extracting: nil,
        activity: %{},
        selecting: false,
        patient: nil
      )

    token = socket.assigns.token

    case params do
      %{"id" => id} ->
        case Medication.get_plan(id, actor: token) do
          {:ok, %Plan{} = plan} ->
            if connected?(socket),
              do: Phoenix.PubSub.subscribe(Aldercove.PubSub, ExtractionAgent.topic(id))

            rows = Plan.entries(plan)
            index = next_review(rows)

            cond do
              params["reload"] != "1" and Layout.stale_script?(get_connect_params(socket)) ->
                {:ok, redirect(socket, to: @path <> "/" <> plan.id <> "?reload=1")}

              plan.extraction ->
                {:ok, watch(socket, plan)}

              rows == [] ->
                {:ok, ScanEditor.init(socket, plan)}

              true ->
                {:ok, show(socket, plan, index, rows)}
            end

          _ ->
            {:ok, redirect(socket, to: "/workspace")}
        end

      _ ->
        case Medication.recent(actor: token, page: [limit: 20]) do
          {:ok, page} ->
            {:ok,
             socket
             |> assign(recent: page)
             |> inbox(0)
             |> allow_upload(:images,
               accept: ~w(.png .jpg .jpeg .pdf .tif .tiff .gif .webp),
               max_entries: 8,
               max_file_size: 20_971_520
             )}

          _ ->
            {:ok, redirect(socket, to: "/workspace")}
        end
    end
  end

  defp next_review(rows) do
    Enum.find_index(rows, & &1["question"]) ||
      Enum.find_index(rows, &(&1["decision"] not in ["confirm", "exclude"])) || 0
  end

  defp watch(socket, plan) do
    job = Plan.extraction(plan)

    if connected?(socket) && !job["status"] && !ExtractionAgent.active?(plan.id) do
      ExtractionAgent.start(plan, socket.assigns.token)
    end

    assign(socket,
      plan: plan,
      extracting: job,
      selecting: false,
      activity: Progress.latest(plan),
      busy: !job["status"] || ExtractionAgent.active?(plan.id),
      message: nil
    )
  end

  def handle_info(
        {:extraction, id, {:stage, version, activity}},
        %{assigns: %{plan: %{id: id, version: version}, extracting: %{}}} = socket
      ) do
    {:noreply, assign(socket, activity: activity, busy: true)}
  end

  def handle_info(
        {:extraction, id, event},
        %{assigns: %{plan: %{id: id}, extracting: %{}}} = socket
      )
      when event in [:changed, :ended], do: {:noreply, refresh_extraction(socket)}

  def handle_info({:extraction, _, _}, socket), do: {:noreply, socket}

  def handle_info(:refresh, socket), do: {:noreply, assign(socket, name: elem(Layout.brand(), 0))}

  def handle_info({:deleted, Plan, ids}, socket) do
    case socket.assigns.plan do
      nil -> {:noreply, act("recent", %{"offset" => "0"}, socket)}
      plan -> {:noreply, if(plan.id in ids, do: redirect(socket, to: @path), else: socket)}
    end
  end

  def handle_info({:deleted, Document, _}, %{assigns: %{plan: nil}} = socket),
    do: {:noreply, inbox(socket, 0)}

  def handle_info({:deleted, _, _}, socket), do: {:noreply, socket}
  def handle_info(:scans_changed, %{assigns: %{plan: %Plan{}}} = socket), do: {:noreply, socket}
  def handle_info(:scans_changed, socket), do: {:noreply, inbox(socket, socket.assigns.offset)}

  defp refresh_extraction(socket) do
    id = socket.assigns.plan.id

    case Medication.get_plan(id, actor: socket.assigns.token) do
      {:ok, %Plan{extraction: nil} = plan} ->
        rows = Plan.entries(plan)
        socket = assign(socket, busy: false, extracting: nil)

        if rows == [],
          do: ScanEditor.init(socket, plan),
          else: show(socket, plan, next_review(rows), rows)

      {:ok, %Plan{} = plan} ->
        assign(socket,
          plan: plan,
          extracting: Plan.extraction(plan),
          activity: Progress.latest(plan),
          busy: ExtractionAgent.active?(id)
        )

      _ ->
        redirect(socket, to: @path)
    end
  end

  defp inbox(socket, offset) do
    case Scanning.inbox(actor: socket.assigns.token, page: [limit: 10, offset: offset]) do
      {:ok, page} -> assign(socket, inbox: page, offset: offset)
      _ -> assign(socket, inbox: nil, offset: 0)
    end
  end

  defp show(socket, plan, index), do: show(socket, plan, index, Plan.entries(plan))

  defp show(socket, plan, index, rows) do
    row = Enum.fetch!(rows, index)

    assign(socket,
      plan: plan,
      selecting: false,
      rows: rows,
      row: row,
      index: index,
      patient: Plan.patient(plan),
      fields: row["fields"] || %{},
      dirty: false,
      suggested_product: nil,
      matches: if(row["assisted"], do: Catalog.search(row["fields"] || %{})),
      message: nil
    )
  end

  def handle_event(event, params, socket), do: {:noreply, act(event, params, socket)}

  defp control(socket, command) do
    %{plan: plan, token: token} = socket.assigns

    with {:ok, current} <- Medication.get_plan(plan.id, actor: token),
         true <- Plan.extraction(current)["next"] == socket.assigns.extracting["next"],
         {:ok, changed} <- Medication.control_extraction(current, command, actor: token) do
      {:ok, changed}
    else
      _ -> :stale
    end
  end

  defp act(event, _, %{assigns: %{extracting: %{}}} = socket)
       when event in ~w(pause stop manual resume) do
    command =
      case event do
        "pause" -> :pause
        "resume" -> :resume
        _ -> :stop
      end

    case control(socket, command) do
      {:ok, plan} when event == "manual" ->
        ScanEditor.edit_page(assign(socket, extracting: nil, busy: false), plan)

      {:ok, plan} ->
        watch(socket, plan)

      :stale ->
        refresh_extraction(socket)
    end
  end

  defp act(_, _, %{assigns: %{busy: true}} = socket), do: socket

  defp act("back_to_progress", _, %{assigns: %{plan: %{extraction: job}}} = socket)
       when is_binary(job), do: refresh_extraction(assign(socket, selecting: false))

  defp act(_, _, %{assigns: %{extracting: %{}}} = socket), do: socket

  defp act(
         "extract",
         _,
         %{
           assigns:
             %{selecting: true, stage: "crop", advanced: false, preparing: nil, pages: count} = a
         } = socket
       )
       when is_integer(count) do
    if a.aspect && !a.failed && !Pages.next_unprepared(a) && map_size(a.crops) == count do
      pages =
        for n <- 1..count do
          %{"view" => Pages.current(%{a | page: n}), "crop" => Pages.box(a.crops[n].rect)}
        end

      case Medication.begin_extraction(a.plan, pages, a.ocr_language, actor: a.token) do
        {:ok, plan} -> watch(socket, plan)
        _ -> assign(socket, message: gettext("Reload this case to continue."))
      end
    else
      socket
    end
  end

  defp act("save", _, %{assigns: %{selecting: true, result: nil}} = socket) do
    %{items: items, plan: plan, token: token} = socket.assigns

    rows =
      items
      |> Enum.reject(&Draft.empty?/1)
      |> Enum.map(fn
        %{"source" => source} = item when map_size(source) == 0 ->
          put_in(item, ["source", "page"], socket.assigns.page)

        item ->
          item
      end)

    result =
      if plan.extraction,
        do: Medication.finish_page(plan, rows, actor: token),
        else: Medication.save_selection(plan, rows, actor: token)

    case result do
      {:ok, updated} ->
        if plan.extraction, do: ExtractionAgent.notify(plan.id, :changed)

        if updated.extraction,
          do: watch(socket, updated),
          else: show(socket, updated, next_review(Plan.entries(updated)))

      _ ->
        assign(socket,
          message: gettext("Select at least one entry. Reload if this case changed.")
        )
    end
  end

  defp act(event, params, %{assigns: %{selecting: true}} = socket),
    do: ScanEditor.act(event, params, socket)

  defp act("validate", _, socket), do: assign(socket, message: nil)
  defp act("remove", %{"ref" => ref}, socket), do: cancel_upload(socket, :images, ref)

  defp act("open", _, %{assigns: %{plan: nil}} = socket) do
    files =
      consume_uploaded_entries(socket, :images, fn %{path: path}, entry ->
        {:ok, {entry.ref, File.read!(path)}}
      end)
      |> Map.new()

    open_files(
      socket,
      Enum.map(socket.assigns.uploads.images.entries, &Map.fetch!(files, &1.ref))
    )
  end

  defp act("inbox", %{"offset" => value}, socket) do
    case Integer.parse(value) do
      {offset, ""} when offset >= 0 -> inbox(socket, offset)
      _ -> socket
    end
  end

  defp act("scan", %{"id" => id}, %{assigns: %{plan: nil}} = socket) do
    case Scanning.fetch(id, socket.assigns.token, :original) do
      {:ok, %Document{} = doc} ->
        open_files(socket, [Aldercove.Secrets.open(doc.original, "scan-original")])

      _ ->
        assign(socket, message: gettext("Could not open this scan."))
    end
  end

  defp act("recent", %{"offset" => value}, socket) do
    with {offset, ""} when offset >= 0 <- Integer.parse(value),
         {:ok, recent} <-
           Medication.recent(actor: socket.assigns.token, page: [offset: offset, limit: 20]) do
      assign(socket, recent: recent)
    else
      _ -> socket
    end
  end

  defp act("editing", %{"_target" => ["choice"], "choice" => choice, "fields" => fields}, socket) do
    case Enum.find(socket.assigns.matches || [], &(&1.package == choice)) do
      nil ->
        socket

      match ->
        fields = Map.put(fields, "package", match.package)

        fields =
          if Regex.match?(~r/^[0-9]{8}$/, match.pzn),
            do: Map.put(fields, "pzn", match.pzn),
            else: fields

        fields = Map.put(fields, "package_size", match.size)

        if String.trim(fields["product"] || "") == "" or
             fields["product"] == socket.assigns.suggested_product do
          assign(socket,
            fields: Map.put(fields, "product", match.product),
            suggested_product: match.product,
            dirty: true,
            message: nil
          )
        else
          assign(socket, fields: fields, suggested_product: nil, dirty: true, message: nil)
        end
    end
  end

  defp act("editing", %{"fields" => fields}, socket) do
    stored = socket.assigns.row["fields"] || %{}
    dirty = Enum.any?(fields, fn {key, value} -> value != Map.get(stored, key, "") end)
    assign(socket, fields: fields, dirty: dirty)
  end

  defp act(event, _, %{assigns: %{dirty: true}} = socket)
       when event in ~w(row add assign select) do
    assign(socket, message: gettext("Confirm, exclude or save this entry before continuing."))
  end

  defp act("select", _, socket) do
    %{plan: plan, row: row} = socket.assigns
    ScanEditor.init(socket, plan, row)
  end

  defp act("add", _, socket), do: act("review", %{"fields" => %{}, "decision" => "add"}, socket)

  defp act("row", %{"index" => n}, %{assigns: %{rows: rows}} = socket) do
    case Integer.parse(n) do
      {index, ""} when index >= 0 and index < length(rows) ->
        show(socket, socket.assigns.plan, index, rows)

      _ ->
        socket
    end
  end

  defp act("review", %{"fields" => fields, "decision" => "search", "query" => query}, socket) do
    assign(socket,
      fields: fields,
      matches: Catalog.search(Map.put(fields, "query", query)),
      message: nil
    )
  end

  defp act(
         "review",
         %{"fields" => fields, "decision" => decision},
         %{assigns: %{plan: %Plan{} = plan, index: index, token: token}} = socket
       ) do
    question = socket.assigns.row["question"]
    fields = if question, do: Map.merge(socket.assigns.row["fields"] || %{}, fields), else: fields

    case Medication.review(plan, socket.assigns.row["original_index"], fields, decision,
           actor: token
         ) do
      {:ok, updated} ->
        rows = Plan.entries(updated)

        next =
          cond do
            decision == "add" -> index + 1
            question -> next_review(rows)
            true -> min(index + 1, length(rows) - 1)
          end

        show(socket, updated, next, rows)

      _ ->
        assign(socket,
          fields: fields,
          message:
            gettext(
              "Check the medication, dosage and PZN. Reload if another reviewer changed this case."
            )
        )
    end
  end

  defp act(
         "assign",
         %{"name" => name, "birth" => birth, "confirmed" => "yes"},
         %{assigns: %{plan: %Plan{} = plan, token: token}} = socket
       ) do
    case Medication.assign_patient(plan, name, birth, true, actor: token) do
      {:ok, updated} ->
        show(socket, updated, 0)

      _ ->
        assign(socket,
          message: gettext("Check the patient details and reload if this case changed.")
        )
    end
  end

  defp act("reopen", _, socket), do: assign(socket, patient: nil)
  defp act(_, _, socket), do: socket

  defp open_files(socket, files) do
    token = socket.assigns.token

    socket
    |> assign(busy: true, message: nil)
    |> start_async(:open, fn -> Medication.open_files(files, actor: token) end)
  end

  def handle_async(:open, {:ok, {:ok, plan}}, socket) do
    {:noreply, push_navigate(socket, to: @path <> "/" <> plan.id)}
  end

  def handle_async(:open, _, socket) do
    {:noreply,
     assign(socket,
       busy: false,
       message: gettext("Could not open the files. Check the format and size.")
     )}
  end

  def handle_async(name, result, socket), do: ScanEditor.handle_async(name, result, socket)

  defp query(row, fields) do
    Enum.find(
      [fields["pzn"], fields["product"], fields["active_ingredient"], fields["description"]],
      fn value ->
        is_binary(value) and String.trim(value) != ""
      end
    ) || if(row["cells"], do: "", else: row["text"])
  end

  defp summary(fields, keys) do
    for key <- keys,
        value = fields[key],
        value != "",
        do: "#{Fields.label(key)} · #{Fields.display(key, value)}"
  end

  defp question_fields(row, fields) do
    keys =
      case row["question"] do
        "dose" -> ["dose" | Enum.filter(Draft.slots(), &fields[&1])]
        "package" -> ~w(product active_ingredient strength form)
        _ -> ~w(active_ingredient product strength form dose) ++ Map.keys(row["fields"] || %{})
      end

    Enum.uniq(keys ++ if(fields["package"], do: ~w(package pzn package_size), else: []))
  end

  defp question("name"), do: gettext("Which medication is shown here?")
  defp question("ocr"), do: gettext("The reading is uncertain. What does the original say?")
  defp question("dose"), do: gettext("What dosage is written in the document?")
  defp question("model"), do: gettext("Are these suggested fields correct?")
  defp question("package"), do: gettext("Which package matches the document?")

  defp status("confirm"), do: gettext("Confirmed")
  defp status("unclear"), do: gettext("Unclear")
  defp status("exclude"), do: gettext("Excluded")
  defp status(_), do: gettext("Pending")

  def render(assigns) do
    ~H"""
    <Applications.bar name={@name} actor={@actor}/>
    <div class="app-title">
      <.link navigate="/workspace">← {gettext("Applications")}</.link>
      <.link :if={@plan} navigate={@path}> / {gettext("Medication plan")}</.link>
      <h1>{if @plan, do: gettext("Case %{id}", id: String.slice(@plan.id,0,8)), else: gettext("Medication plan")}</h1>
    </div>
    <p :if={!@selecting && @message} role="alert">{@message}</p>
    <div :if={!@plan} class="med-columns">
      <section>
        <h2>{gettext("New case")}</h2>
        <p>{gettext("Paste screenshots or open images and PDFs. Drag over the text you want to read.")}</p>
        <form id="med-upload" phx-hook="Snippets" phx-change="validate" phx-submit="open" phx-drop-target={@uploads.images.ref}>
          <.live_file_input upload={@uploads.images} disabled={@busy}/>
          <small>{gettext("Up to 8 files, 20 MiB in total.")}</small>
          <div :for={entry <- @uploads.images.entries}>
            {entry.client_name}
            <button type="button" phx-click="remove" phx-value-ref={entry.ref}>{gettext("Remove")}</button>
            <small :if={!entry.valid?}>{gettext("Check the format and size.")}</small>
          </div>
          <button disabled={@busy || @uploads.images.entries == [] || upload_errors(@uploads.images) != [] || Enum.any?(@uploads.images.entries, &(!&1.valid?))}>{if @busy, do: gettext("Opening…"), else: gettext("Open files")}</button>
        </form>
        <div :if={@inbox} id="med-inbox">
          <h2>{gettext("Inbox")}</h2>
          <small>{gettext("Opening a scan copies the full file into a new medication case.")}</small>
          <.live_component :if={"scans.delete" in @actor.grants} module={Aldercove.Web.Cleanup} id="cleanup-scans" resource={Document} token={@token}/>
          <div :for={doc <- @inbox.results} class="cleanup-item">
          <button class="med-row" phx-click="scan" phx-value-id={doc.id} disabled={@busy}>
            <strong>{Document.name(doc)}</strong><span>{Calendar.strftime(doc.received_at,"%Y-%m-%d %H:%M")}</span>
          </button>
          <button :if={"scans.delete" in @actor.grants} class="remove-record" phx-target="#cleanup-scans" phx-click="single" phx-value-id={doc.id} disabled={@busy}>{gettext("Delete")}</button>
          </div>
          <button :if={@offset > 0} phx-click="inbox" phx-value-offset={@offset-10}>{gettext("Newer")}</button>
          <button :if={@inbox.more?} phx-click="inbox" phx-value-offset={@offset+10}>{gettext("Older")}</button>
        </div>
      </section>
      <section>
        <h2>{gettext("Recent cases")}</h2>
        <p :if={@recent.results == []}>{gettext("No cases yet.")}</p>
        <.live_component :if={"medication.delete" in @actor.grants} module={Aldercove.Web.Cleanup} id="cleanup-cases" resource={Plan} token={@token}/>
        <div :for={plan <- @recent.results} class="cleanup-item">
        <.link class="scan-item" navigate={@path <> "/" <> plan.id}>
          <strong>{gettext("Case %{id}", id: String.slice(plan.id,0,8))}</strong>
          <small>{Calendar.strftime(plan.updated_at,"%Y-%m-%d %H:%M UTC")}</small>
        </.link>
        <button :if={"medication.delete" in @actor.grants} class="remove-record" phx-target="#cleanup-cases" phx-click="single" phx-value-id={plan.id} disabled={@busy}>{gettext("Delete")}</button>
        </div>
        <button :if={@recent.offset > 0} phx-click="recent" phx-value-offset={@recent.offset-20}>{gettext("Newer")}</button>
        <button :if={@recent.more?} phx-click="recent" phx-value-offset={@recent.offset+20}>{gettext("Older")}</button>
      </section>
    </div>
    <ScanEditor.Components.editor :if={@selecting} {assigns}/>
    <Aldercove.Web.ExtractionView.panel :if={@extracting} plan={@plan} job={@extracting} activity={@activity} busy={@busy}/>
    <div :if={@plan && !@patient && !@selecting && !@extracting} id="med-review" class="med-columns">
      <section>
        <button phx-click="select">{if @row["question"], do: gettext("Advanced editor"), else: gettext("Edit selections")}</button>
        <h2>{gettext("Page %{number}", number: @row["source"]["page"] || 1)}</h2>
        <div class="med-source">
          <img src={MedicationController.preview_url(@plan.id,@row["source"]["page"] || 1, @row["source"]["view"], @row["crop"])} alt={gettext("Screenshot")}/>
          <svg :if={@row["source"]["box"]} viewBox={MedicationController.view_box(@row["crop"])} preserveAspectRatio="none" aria-hidden="true">
            <% [x,y,w,h] = @row["source"]["box"] %>
            <rect x={x} y={y} width={w} height={h}/>
          </svg>
        </div>
        <p :if={!@row["question"]}>{gettext("Check for missing rows. Add any medication that recognition missed.")}</p>
        <button :if={!@row["question"]} type="button" phx-click="add">{gettext("Add entry")}</button>
        <nav :if={!@row["question"]}>
          <button :for={{row,i} <- Enum.with_index(@rows)} class="med-row" aria-current={to_string(@index == i)} phx-click="row" phx-value-index={i}>
            <span>{i+1}. {row["text"]}</span><strong>{status(row["decision"])}</strong>
          </button>
        </nav>
      </section>
      <div>
        <section>
          <h2 :if={@row["question"]} id="clarification">{question(@row["question"])}</h2>
          <p :if={@row["question"]}>{gettext("Leave missing information blank. You will review all entries before confirming.")}</p>
          <h2 :if={!@row["question"]}>{gettext("Review entry %{n} of %{total}", n: @index+1, total: length(@rows))}</h2>
          <p :if={@row["model_fields"]} class="model-note">{gettext("Local model suggestions")} · {Enum.map_join(@row["model_fields"], ", ", &Fields.label/1)}</p>
          <div :if={@row["cells"]} class="row-cells">
            <div :for={cell <- @row["cells"]}>
              <small>{Fields.labels(cell)}</small><code>{cell["text"]}</code>
              <small :if={cell["alternative"]}>{gettext("Second reading")} · {cell["alternative"]}</small>
              <small :if={cell["original"] && cell["original"] != cell["text"]}>{gettext("Original OCR")} · {cell["original"]}</small>
            </div>
          </div>
          <code :if={!@row["cells"]}>{if @row["text"] == "", do: gettext("Manual entry"), else: @row["text"]}</code>
          <form id={"entry-#{@index}-#{@plan.version}"} phx-change="editing" phx-submit="review" autocomplete="off">
            <label :if={!@row["question"] || @row["question"] == "package"}>{gettext("Search local packages by name or PZN")}
              <input name="query" value={String.replace(query(@row,@fields), ~r/\R/u, " ")} maxlength="2000"/>
            </label>
            <button :if={!@row["question"] || @row["question"] == "package"} name="decision" formnovalidate value="search">{gettext("Search")}</button>
            <small :if={@matches == [] && !@row["question"]}>{gettext("No local match. Check the catalog or enter the package manually.")}</small>
            <label :if={!@row["question"] || @row["question"] == "package"} :for={match <- @matches || []}>
              <input type="radio" name="choice" value={match.package} checked={@fields["package"] == match.package}/>{match.package}
              <strong :if={match.conflicts != []} class="conflict">{gettext("Check differences in %{fields}",fields: Enum.map_join(match.conflicts,", ",&Fields.label/1))}</strong>
            </label>
            <div :if={@row["question"]} class="med-fields">
              <label :for={key <- question_fields(@row, @fields)}>
                {Fields.label(key)}
                <Fields.editor field={key} name={"fields[#{key}]"} value={@fields[key]} />
              </label>
            </div>
            <button :if={@row["question"]} name="decision" value="answer">{gettext("Save answer and continue")}</button>
            <small :if={!@row["question"]}>{gettext("Verify the trade name or active ingredient and the dosage. Use a written schedule or all four time slots. Leave unknown values blank.")}</small>
            <fieldset :if={!@row["question"]} :for={{title,keys} <- [{gettext("Medication"),Draft.primary()},{gettext("Time of day"),Draft.slots()},{gettext("Further ingredients"),Draft.combinations()},{gettext("Additional information"),Draft.other()}]} class="draft-group">
              <legend>{title}</legend>
              <div class="med-fields">
                <label :for={key <- keys}>
                  {Fields.label(key)}
                  <Fields.editor field={key} name={"fields[#{key}]"} value={@fields[key]} original={@row["fields"][key]} />
                </label>
              </div>
            </fieldset>
            <button :if={!@row["question"]} name="decision" value="confirm">{gettext("Confirm entry")}</button>
            <button class="secondary" name="decision" formnovalidate value="unclear">{gettext("Save as unclear")}</button>
            <button :if={!@row["question"]} class="secondary" name="decision" formnovalidate value="exclude">{gettext("Exclude row")}</button>
          </form>
        </section>
        <section :if={!@dirty && Plan.ready?(@rows)}>
          <h2>{gettext("Assign patient")}</h2>
          <p :for={item <- @rows} :if={item["decision"] == "confirm"}>
            {Enum.join(summary(item["fields"],Draft.keys())," / ")}
          </p>
          <form id="patient" phx-hook="Patient" phx-submit="assign" autocomplete="off">
            <label>{gettext("Optional text file with name and birth date on separate lines")}<input type="file" accept=".txt"/></label>
            <small hidden>{gettext("Could not read the file. Enter the details manually.")}</small>
            <label>{gettext("Patient name")}<input name="name" required maxlength="200"/></label>
            <label>{gettext("Date of birth")}<input name="birth" type="date" required/></label>
            <label><input type="checkbox" required name="confirmed" value="yes"/>{gettext("I verified the patient and all included entries against the source.")}</label>
            <button>{gettext("Preview draft")}</button>
          </form>
        </section>
      </div>
    </div>
    <section :if={@plan && @patient} id="med-print" phx-hook="PrintDraft">
      <h2>{gettext("Medication draft · For review only")}</h2>
      <p>{@patient["name"]} · {@patient["birth"]}</p>
      <table>
        <thead><tr><th :for={key <- Draft.primary()}>{Fields.label(key)}</th></tr></thead>
        <tbody>
          <%= for row <- @rows, row["decision"] == "confirm" do %>
            <tr><td :for={key <- Draft.primary()}>{row["fields"][key]}</td></tr>
            <% details=summary(row["fields"],Draft.combinations() ++ Draft.slots() ++ Draft.other()) %>
            <tr :if={details != []}><td colspan="8">{Enum.join(details," / ")}</td></tr>
          <% end %>
        </tbody>
      </table>
      <button type="button" id="print-draft">{gettext("Print draft")}</button>
      <button phx-click="reopen">{gettext("Return to review")}</button>
    </section>
    """
  end
end
