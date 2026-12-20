defmodule Aldercove.Web.ScanEditor do
  @moduledoc "Coordinates the medication editor's page, layout and result events."
  import Phoenix.Component, only: [assign: 2]
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Scanning.{Adjustment, Document, Layout, OCR}
  alias Aldercove.Medication.{Draft, PageView, Plan}
  alias Aldercove.Web.ScanEditor.{Pages, Recognition}

  def init(socket, plan, focus \\ nil) do
    # Saved selections use the exact coordinate system they were reviewed in.
    rows = Plan.indexed_items(plan)

    views =
      Enum.reduce(rows, PageView.load(plan.id, socket.assigns.token), fn
        %{"source" => %{"page" => page, "box" => _} = source}, acc ->
          Map.put(acc, page, source["view"] || Adjustment.default())

        _, acc ->
          acc
      end)

    crops = Pages.saved_crops(rows)

    socket
    |> assign(
      plan: plan,
      selecting: true,
      items: Pages.editable(rows),
      page: focus["source"]["page"] || 1,
      advanced: rows != [] || !is_nil(focus),
      stage:
        cond do
          rows != [] -> "scan"
          focus != nil -> "image"
          true -> "crop"
        end,
      adjustments: views,
      layouts: %{},
      draft_layout: nil,
      result: nil,
      crop_pages: MapSet.new(Map.keys(crops)),
      crops: crops,
      ready_pages: MapSet.new(rows, & &1["source"]["page"]),
      scan_queue: nil,
      scan_errors: %{},
      aspects: %{},
      hide_images: false,
      pending_pages: nil,
      preparing: nil,
      tool: "read",
      aspect: nil,
      revision: 0,
      busy: false,
      message: nil,
      pages: nil,
      failed: false,
      words_by_page: %{},
      languages: OCR.languages(),
      ocr_language: OCR.default(socket.assigns.actor.language)
    )
    |> Pages.focus_crop(focus)
  end

  def edit_page(socket, plan) do
    job = Plan.extraction(plan)
    page = job["next"]
    selection = Enum.at(job["pages"], page - 1)
    rows = job["draft"] || []

    crop =
      Map.get_lazy(Pages.saved_crops(rows), page, fn ->
        %{Pages.new_crop() | rect: Pages.rect(selection["crop"])}
      end)

    layouts =
      if job["layout"],
        do: %{page => %{lines: job["layout"], candidates: Layout.empty(), spacing: 50}},
        else: %{}

    socket
    |> init(plan, %{})
    |> assign(
      page: page,
      stage: if(rows == [], do: "crop", else: "scan"),
      items: Pages.editable(rows),
      adjustments: %{page => selection["view"]},
      pending_pages: [],
      ocr_language: job["language"],
      crops: %{page => crop},
      layouts: layouts
    )
  end

  def act("advanced", _, socket), do: assign(socket, advanced: true, stage: "image")

  def act("toggle_images", _, socket),
    do: assign(socket, hide_images: !socket.assigns.hide_images)

  def act("edit_lines", %{"number" => number}, %{assigns: %{busy: false, stage: "scan"}} = socket) do
    with {page, ""} <- Integer.parse(number),
         %{pending: false} <- socket.assigns.crops[page] do
      socket = Pages.activate(socket, page)
      assign(socket, draft_layout: Recognition.page_layout(socket.assigns), tool: "rows")
    else
      _ -> socket
    end
  end

  def act("cancel_lines", _, socket),
    do: assign(socket, draft_layout: nil, tool: "read", message: nil)

  def act(
        "apply_lines",
        _,
        %{assigns: %{busy: false, page: page, draft_layout: %{} = layout}} = socket
      ) do
    previous = Recognition.page_layout(socket.assigns)

    socket =
      assign(socket,
        layouts: Map.put(socket.assigns.layouts, page, layout),
        draft_layout: nil,
        tool: "read",
        message: nil
      )

    if layout.lines == previous.lines do
      socket
    else
      Recognition.read_crop(socket, %{"reuse" => socket.assigns.words_by_page[page] || []})
    end
  end

  def act(
        "layout_tool",
        %{"tool" => tool},
        %{assigns: %{draft_layout: %{}, busy: false}} = socket
      )
      when tool in ~w(rows columns) do
    assign(socket, tool: tool)
  end

  def act(
        "remove_line",
        %{"axis" => axis, "position" => position},
        %{assigns: %{draft_layout: %{lines: lines}, busy: false}} = socket
      )
      when axis in ~w(rows columns) do
    remaining = Enum.reject(lines[axis], &(to_string(&1) == position))
    change_layout(socket, Map.put(lines, axis, remaining), nil)
  end

  def act(
        "layout_lines",
        %{"id" => id, "page" => page, "revision" => revision, "lines" => lines},
        %{assigns: %{busy: false, plan: %{id: id}, page: page, revision: revision}} = socket
      ) do
    change_layout(socket, lines, nil)
  end

  def act(
        "spacing",
        %{"spacing" => value},
        %{assigns: %{draft_layout: %{} = layout, busy: false}} = socket
      )
      when is_binary(value) do
    case Integer.parse(value) do
      {level, ""} when level in 0..100 ->
        change_layout(socket, Layout.select(layout.candidates, level), level)

      _ ->
        socket
    end
  end

  def act("reset_lines", _, %{assigns: %{busy: false}} = socket),
    do: act("spacing", %{"spacing" => "50"}, socket)

  def act("clear_lines", _, %{assigns: %{busy: false}} = socket),
    do: change_layout(socket, Layout.empty(), nil)

  def act("ocr_options", params, %{assigns: %{busy: false}} = socket) do
    %{ocr_language: current, languages: languages} = socket.assigns
    language = Map.get(params, "language", current)

    if language in languages, do: assign(socket, ocr_language: language), else: socket
  end

  def act(
        "read_crop",
        _,
        %{assigns: %{plan: %{extraction: job}, busy: false, aspect: aspect}} = socket
      )
      when is_binary(job) and is_number(aspect) do
    socket |> assign(stage: "scan") |> Recognition.read_crop()
  end

  def act(
        "read_crop",
        _,
        %{assigns: %{stage: "crop", page: page, pages: count, busy: false}} = socket
      )
      when is_integer(count) do
    assigns = socket.assigns

    if assigns.crops[page] && assigns.aspect && !Pages.optimizing?(assigns) && !assigns.failed do
      socket = assign(socket, ready_pages: MapSet.put(assigns.ready_pages, page))

      case Pages.next_unprepared(assigns) do
        nil ->
          Recognition.scan_all(socket)

        next ->
          Pages.navigate(socket, next)
      end
    else
      socket
    end
  end

  def act(
        "read_crop",
        _,
        %{assigns: %{stage: "scan", busy: false, pages: count}} = socket
      )
      when is_integer(count), do: Recognition.scan_all(socket)

  def act(
        "map_column",
        %{"row" => row, "column" => col, "slot" => slot, "field" => value},
        %{assigns: %{busy: false}} = socket
      ) do
    items = socket.assigns.items

    with {i, ""} when i >= 0 <- Integer.parse(row),
         {j, ""} when j >= 0 <- Integer.parse(col),
         {k, ""} when k >= 0 <- Integer.parse(slot),
         true <- is_binary(value),
         %{"cells" => cells} <- Enum.at(items, i),
         cell when is_map(cell) <- Enum.at(cells, j),
         keys = Draft.attributes(cell),
         true <- k <= length(keys),
         field = change_attribute(keys, k, value),
         {:ok, updated} <- Draft.map_column(items, i, j, field) do
      assign(socket, items: updated, words_by_page: %{}, message: nil)
    else
      _ -> assign(socket, message: gettext("Assign each field only once per crop."))
    end
  end

  def act(
        "edit_result",
        %{"item" => index, "column" => column},
        %{assigns: %{busy: false, stage: "scan"}} = socket
      ) do
    with {i, ""} when i >= 0 <- Integer.parse(index),
         {col, ""} when col >= 0 <- Integer.parse(column),
         %{} = row <- Enum.at(socket.assigns.items, i),
         %{} = cell <- Enum.at(row["cells"] || [row], col) do
      original = if cell["original"] != cell["text"], do: cell["original"]
      assign(socket, result: %{index: i, col: col, row: row, original: original}, message: nil)
    else
      _ -> socket
    end
  end

  def act("cancel_result", _, socket), do: assign(socket, result: nil, message: nil)

  def act(
        "save_result",
        %{"text" => text} = params,
        %{assigns: %{result: %{index: i, col: col, row: row}, items: items}} = socket
      )
      when is_binary(text) and byte_size(text) <= 8000 do
    with :ok <- learn_name(params["learn_name"], socket.assigns.token) do
      updated = Draft.correct(row, col, text, params["parts"] || %{})

      items =
        if i == length(items), do: items ++ [updated], else: List.replace_at(items, i, updated)

      assign(socket, items: items, result: nil, words_by_page: %{}, message: nil)
    else
      _ ->
        assign(socket,
          message:
            gettext(
              "Could not save the name. Use one word with at least three letters, or leave it blank."
            )
        )
    end
  end

  def act("clear_all", _, %{assigns: %{busy: false, plan: %{id: _}}} = socket) do
    assign(socket, words_by_page: %{}, items: Pages.editable([]), message: nil)
  end

  def act("add", _, %{assigns: %{busy: false, items: items}} = socket) do
    index = if items == [Document.manual("")], do: 0, else: length(items)
    row = %{"text" => "", "source" => %{"page" => socket.assigns.page}}
    assign(socket, result: %{index: index, col: 0, row: row, original: nil}, message: nil)
  end

  def act("remove", %{"index" => index}, %{assigns: %{busy: false, items: items}} = socket) do
    case Integer.parse(index) do
      {i, ""} when i >= 0 ->
        assign(socket,
          words_by_page: %{},
          items: Pages.editable(List.delete_at(items, i)),
          message: nil
        )

      _ ->
        socket
    end
  end

  def act("reread", _, %{assigns: %{busy: false, result: %{row: item, col: col}}} = socket),
    do: Recognition.reread(socket, item, col)

  def act(event, params, socket), do: Pages.act(event, params, socket)

  defp learn_name(name, _) when name in [nil, ""], do: :ok
  defp learn_name(name, token), do: Aldercove.Medication.learn_name(name, actor: token)

  def handle_async({:optimize, _, _} = name, result, socket),
    do: Pages.handle_async(name, result, socket)

  def handle_async(name, result, socket), do: Recognition.handle_async(name, result, socket)

  defp change_attribute(keys, slot, value) do
    case Enum.reject(List.replace_at(keys ++ [""], slot, value), &(&1 == "")) do
      [] -> nil
      [one] -> one
      multiple -> multiple
    end
  end

  defp inside_crop?(%{crops: crops, page: page}, lines) when is_map_key(crops, page) do
    rect = crops[page].rect

    Enum.all?(lines["rows"], &(&1 > rect["top"] and &1 < rect["bottom"])) and
      Enum.all?(lines["columns"], &(&1 > rect["left"] and &1 < rect["right"]))
  end

  defp inside_crop?(_, _), do: false

  defp change_layout(%{assigns: %{draft_layout: nil}} = socket, _, _), do: socket

  defp change_layout(socket, lines, level) do
    draft = socket.assigns.draft_layout

    if Layout.valid?(lines) and inside_crop?(socket.assigns, lines) do
      assign(socket,
        draft_layout: %{draft | lines: lines, spacing: level || draft.spacing},
        message: nil
      )
    else
      assign(socket,
        message: gettext("Too many cells. Select a smaller area or remove separators.")
      )
    end
  end
end
