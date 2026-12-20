defmodule Aldercove.Web.ScanEditor.Pages do
  @moduledoc "Page navigation, background optimization and crop coordinates for the scan editor."
  import Phoenix.Component, only: [assign: 2]
  import Phoenix.LiveView, only: [start_async: 3]
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Medication.Plan
  alias Aldercove.Scanning.{Adjustment, Document}

  @whole %{"left" => 0, "top" => 0, "right" => 1, "bottom" => 1}

  def whole, do: @whole

  def act("stage", %{"step" => step}, %{assigns: %{busy: false}} = socket)
      when step in ~w(image crop scan) do
    %{crop_pages: pages, page: page} = socket.assigns

    pages =
      case step do
        "crop" -> MapSet.put(pages, page)
        "image" -> MapSet.delete(pages, page)
        "scan" -> pages
      end

    assign(socket, stage: step, advanced: true, crop_pages: pages, tool: "read", message: nil)
  end

  def act("turn", %{"step" => step}, %{assigns: %{busy: false}} = socket)
      when step in ["1", "-1"] do
    view = current(socket.assigns)
    adjust(socket, %{view | "turn" => Integer.mod(view["turn"] + String.to_integer(step), 4)})
  end

  def act("adjust", params, %{assigns: %{busy: false}} = socket) do
    old = current(socket.assigns)

    case Adjustment.parse(Map.put(params, "turn", to_string(old["turn"]))) do
      {:ok, view} -> adjust(socket, view)
      _ -> socket
    end
  end

  def act("reset_page", _, %{assigns: %{busy: false}} = socket),
    do: adjust(socket, Adjustment.default())

  def act(
        "rescan_page",
        _,
        %{assigns: %{page: page, items: items, busy: false, aspect: aspect}} = socket
      )
      when is_number(aspect) do
    kept = Enum.reject(items, &(&1["source"]["page"] == page && &1["source"]["box"]))

    socket
    |> assign(
      items: editable(kept),
      stage: "image",
      crop_pages: MapSet.delete(socket.assigns.crop_pages, page),
      words_by_page: %{},
      tool: "read",
      ready_pages: MapSet.delete(socket.assigns.ready_pages, page),
      crops: Map.put(socket.assigns.crops, page, new_crop()),
      layouts: Map.delete(socket.assigns.layouts, page),
      adjustments: Map.delete(socket.assigns.adjustments, page),
      revision: socket.assigns.revision + 1
    )
    |> optimize()
  end

  def act("straighten", _, %{assigns: %{busy: false, aspect: aspect}} = socket)
      when is_number(aspect), do: optimize(socket)

  def act(
        "loaded",
        %{"id" => id, "page" => page, "count" => n} = params,
        %{assigns: %{plan: %{id: id}}} = socket
      )
      when n in 1..10000 and page in 1..n//1 do
    aspect = params["aspect"]
    aspect = if is_number(aspect) and aspect > 0 and aspect <= 40_000_000, do: aspect, else: 1.0

    socket = assign(socket, aspects: Map.put(socket.assigns.aspects, page, aspect))

    if socket.assigns.page == page do
      loaded(socket, page, n, aspect)
    else
      socket
    end
  end

  def act(
        "unavailable",
        %{"id" => id, "page" => page},
        %{assigns: %{plan: %{id: id}, page: page}} = socket
      ),
      do: assign(socket, failed: true)

  def act("page", _, %{assigns: %{plan: %{extraction: job}}} = socket) when is_binary(job),
    do: socket

  def act("page", %{"number" => n}, %{assigns: %{busy: false, pages: count}} = socket)
      when is_integer(count) do
    case Integer.parse(n) do
      {page, ""} when page >= 1 and page <= count ->
        navigate(socket, page)

      _ ->
        socket
    end
  end

  def act("activate", %{"number" => n}, %{assigns: %{stage: "scan", busy: false}} = socket) do
    case Integer.parse(n) do
      {page, ""} when is_map_key(socket.assigns.crops, page) -> activate(socket, page)
      _ -> socket
    end
  end

  def act("focus_crop", %{"index" => index}, %{assigns: %{stage: "scan", items: items}} = socket) do
    case Integer.parse(index) do
      {i, ""} when i >= 0 -> focus_crop(socket, Enum.at(items, i))
      _ -> socket
    end
  end

  def act(
        "adjust_crop",
        %{"rect" => rect, "page" => page, "id" => id},
        %{assigns: %{busy: false, plan: %{id: id}, page: page, crops: crops}} = socket
      )
      when is_map_key(crops, page) do
    if valid_crop?(rect) and not optimizing?(socket.assigns) and crops[page].rect != rect do
      set_crop(socket, %{crops[page] | rect: Map.take(rect, Map.keys(@whole)), pending: true})
    else
      socket
    end
  end

  def act(_, _, socket), do: socket

  def focus_crop(
        %{assigns: %{page: page}} = socket,
        %{"source" => %{"page" => page}, "crop" => box, "crop_id" => id}
      )
      when is_list(box) do
    socket |> set_crop(saved_crop(id, box)) |> assign(stage: "scan")
  end

  def focus_crop(socket, _), do: socket

  defp loaded(socket, page, n, aspect) do
    pending =
      socket.assigns.pending_pages ||
        Enum.reject(1..n, &Map.has_key?(socket.assigns.adjustments, &1))

    pending = if page in pending, do: [page | List.delete(pending, page)], else: pending

    socket
    |> assign(
      pages: n,
      failed: false,
      aspect: aspect,
      pending_pages: pending,
      crops: Map.put_new_lazy(socket.assigns.crops, page, &new_crop/0)
    )
    |> prepare_next()
  end

  def next_unprepared(%{pages: nil}), do: nil

  def next_unprepared(%{pages: count, page: current, ready_pages: ready}) do
    Enum.find(1..count, &(&1 != current and not MapSet.member?(ready, &1)))
  end

  def navigate(socket, page) do
    step =
      if !socket.assigns.advanced || MapSet.member?(socket.assigns.crop_pages, page),
        do: "crop",
        else: "image"

    socket |> activate(page) |> assign(stage: step, aspect: nil)
  end

  def activate(socket, page) do
    assign(socket,
      page: page,
      aspect: socket.assigns.aspects[page],
      tool: "read",
      failed: false,
      message: nil
    )
  end

  defp optimize(socket) do
    %{page: page, preparing: preparing, pending_pages: pending} = socket.assigns

    if preparing == page or page in pending do
      socket
    else
      socket |> assign(pending_pages: [page | pending], message: nil) |> prepare_next()
    end
  end

  # One page at a time. Only OCR takes the editor's busy lock.
  def prepare_next(
        %{assigns: %{selecting: true, preparing: nil, pending_pages: [page | rest]}} = socket
      ) do
    %{plan: %{id: id}, token: token, ocr_language: language} = socket.assigns

    socket
    |> assign(preparing: page, pending_pages: rest)
    |> start_async({:optimize, id, page}, fn ->
      with {:ok, image, _} <- Plan.load_page(id, page, token),
           do: Adjustment.automatic(image, language)
    end)
  end

  def prepare_next(socket), do: socket

  def optimizing?(assigns),
    do: assigns.preparing == assigns.page or assigns.page in (assigns.pending_pages || [])

  def saved_crops(rows) do
    for %{"crop" => box, "crop_id" => id, "source" => %{"page" => page}} <- rows,
        is_list(box),
        into: %{},
        do: {page, saved_crop(id, box)}
  end

  defp saved_crop(id, box) do
    %{
      id: id,
      rect: rect(box),
      pending: false
    }
  end

  defdelegate rect(box), to: Aldercove.Medication.Extraction

  def box(%{"left" => l, "top" => t, "right" => r, "bottom" => b}), do: [l, t, r - l, b - t]

  def new_crop, do: %{id: Ecto.UUID.generate(), rect: @whole, pending: true}

  defp set_crop(socket, crop) do
    %{page: page, crops: crops, layouts: layouts} = socket.assigns

    assign(socket,
      stage: "crop",
      ready_pages:
        if(crop.pending,
          do: MapSet.delete(socket.assigns.ready_pages, page),
          else: socket.assigns.ready_pages
        ),
      crops: Map.put(crops, page, crop),
      layouts: Map.delete(layouts, page),
      words_by_page: %{},
      tool: "read",
      message: nil
    )
  end

  defp valid_crop?(%{"top" => t, "bottom" => b, "left" => l, "right" => r}) do
    Enum.all?([t, b, l, r], &is_number/1) and 0 <= t and t < b and b <= 1 and 0 <= l and l < r and
      r <= 1
  end

  defp valid_crop?(_), do: false

  def current(%{adjustments: views, page: page}), do: Map.get(views, page, Adjustment.default())

  def with_view(item, view) do
    update_in(item, ["source"], fn source ->
      if view == Adjustment.default(),
        do: Map.delete(source, "view"),
        else: Map.put(source, "view", view)
    end)
  end

  defp adjust(socket, view) do
    adjust(socket, socket.assigns.page, view, socket.assigns.aspect)
  end

  defp adjust(socket, page, view, aspect) do
    %{items: items, adjustments: views} = socket.assigns

    if is_nil(aspect) or view == views[page] do
      socket
    else
      items = reproject(items, page, view, aspect)

      saved =
        Aldercove.Medication.remember_page(socket.assigns.plan.id, page, view,
          actor: socket.assigns.token
        )

      socket =
        assign(socket,
          items: items,
          adjustments: Map.put(views, page, view),
          ready_pages: MapSet.delete(socket.assigns.ready_pages, page),
          layouts: Map.delete(socket.assigns.layouts, page),
          crops:
            Map.put(
              socket.assigns.crops,
              page,
              Map.get_lazy(saved_crops(items), page, &new_crop/0)
            )
        )

      socket =
        if page == socket.assigns.page do
          assign(socket,
            revision: socket.assigns.revision + 1,
            tool: "read",
            words_by_page: %{},
            failed: false,
            message: nil
          )
        else
          socket
        end

      case saved do
        {:ok, _} -> socket
        _ -> assign(socket, message: gettext("Could not save page settings."))
      end
    end
  end

  # Always transform from the first view. Repeated rotations must not enlarge the boxes.
  def reproject(items, page, view, aspect) do
    Enum.map(items, fn
      %{"source" => %{"page" => ^page, "box" => _} = source} = item ->
        anchor = item["anchor"] || source
        original_view = anchor["view"] || Adjustment.default()
        transform = &Adjustment.box(&1, original_view, view, aspect)

        item
        |> Map.put("anchor", anchor)
        |> put_in(["source", "box"], transform.(anchor["box"]))
        |> transform_cells(transform)
        |> transform_crop(transform)
        |> with_view(view)

      item ->
        item
    end)
  end

  defp transform_cells(%{"cells" => cells} = item, transform) when is_list(cells) do
    originals = item["cell_anchors"] || Enum.map(cells, & &1["box"])

    cells =
      Enum.zip_with(cells, originals, fn cell, box -> Map.put(cell, "box", transform.(box)) end)

    Map.merge(item, %{"cell_anchors" => originals, "cells" => cells})
  end

  defp transform_cells(item, _), do: item

  defp transform_crop(%{"crop" => crop} = item, transform) when is_list(crop) do
    original = item["crop_anchor"] || crop
    Map.merge(item, %{"crop_anchor" => original, "crop" => transform.(original)})
  end

  defp transform_crop(item, _), do: item

  def editable([]), do: [Document.manual("")]
  def editable(lines), do: lines

  def handle_async(
        {:optimize, id, page},
        result,
        %{assigns: %{plan: %{id: id}, preparing: page}} = socket
      ) do
    socket = assign(socket, preparing: nil)

    socket =
      case result do
        {:ok, {:ok, view, aspect}} ->
          adjust(socket, page, view, aspect)

        _ when socket.assigns.page == page ->
          assign(socket,
            message: gettext("Could not determine orientation. Rotate the page manually.")
          )

        _ ->
          socket
      end

    {:noreply, prepare_next(socket)}
  end

  def handle_async(_, _, socket), do: {:noreply, socket}
end
