defmodule Aldercove.MedicationTest do
  use ExUnit.Case
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  alias Aldercove.{Identity, Medication, Repo}
  alias Aldercove.Medication.{Catalog, Plan}
  @endpoint Aldercove.Web.Endpoint
  @pdf File.read!(Path.join(__DIR__, "fixtures/selection.pdf"))
  @image File.read!(Path.join(__DIR__, "fixtures/table.png"))

  defp stage(view, step) do
    if has_element?(view, "[phx-click=advanced]"),
      do: view |> element("[phx-click=advanced]") |> render_click()

    view |> element(".scan-steps [phx-value-step='#{step}']") |> render_click()
  end

  defp open_result(view, key) do
    [index | column] = String.split(key, "-")
    assert has_element?(view, "#item-#{key}.reading[aria-haspopup=dialog]")
    render_hook(view, "edit_result", %{"item" => index, "column" => List.first(column, "0")})
  end

  defp correct(view, key, text) do
    open_result(view, key)
    view |> form("#edit-reading", %{text: text}) |> render_submit()
  end

  defp read_crop(view, params) do
    render_hook(view, "adjust_crop", params)
    view |> element("[phx-click=read_crop]") |> render_click()
  end

  setup do
    for table <- ~w(medication_plans sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    {:ok, code} = Identity.setup()
    {:ok, _} = Identity.redeem(code, "review@example.org", "a temporary password")
    {:ok, token} = Identity.sign_in("review@example.org", "a temporary password")
    %{token: token, conn: init_test_session(build_conn(), %{"token" => token})}
  end

  test "only explicitly saved names enter the local reread dictionary", %{
    token: token,
    conn: conn
  } do
    path = Medication.Dictionary.path()
    on_exit(fn -> File.rm(path) end)
    assert {:error, _} = Medication.learn_name("Linezolid", actor: nil)
    assert {:error, _} = Medication.learn_name("Linezolid 600 mg", actor: token)
    assert {:error, _} = Medication.learn_name("Linezolid\nOther", actor: token)
    refute File.exists?(path)

    {:ok, plan} = Medication.open_files([@image], actor: token)
    row = %{"text" => "original", "source" => %{"page" => 1, "box" => [0, 0, 1, 1]}}
    {:ok, plan} = Medication.save_selection(plan, [row], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    view |> element("button[phx-click=select]") |> render_click()
    correct(view, "0", "Linezolid 600 mg")
    refute File.exists?(path)
    open_result(view, "0")

    view
    |> form("#edit-reading", %{text: "Linezolid 600 mg", learn_name: "Linezolid"})
    |> render_submit()

    refute has_element?(view, "#result-editor")
    assert :ok = Medication.learn_name("linezolid", actor: token)
    assert File.read!(path) == "Linezolid\n"
    open_result(view, "0")
    view |> element("#result-editor .reread") |> render_click()
    render_async(view, 10000)
    assert_push_event(view, "reading_updated", %{text: text})
    assert text =~ "Fresh"
    assert File.read!(path) == "Linezolid\n"
  end

  test "guided extraction asks with the source, persists answers and returns to human review", %{
    conn: conn,
    token: token
  } do
    {:ok, plan} = Medication.open_files([@image], actor: token)
    path = "/workspace/medication/#{plan.id}"
    {:ok, view, _} = live(conn, path)
    render_hook(view, "loaded", %{id: plan.id, page: 1, count: 1})
    render_async(view, 30000)
    assert has_element?(view, ".crop-frame")
    refute has_element?(view, ".scan-steps")
    view |> element("[phx-click=extract]") |> render_click()
    assert has_element?(view, "#extraction")
    wait_for_question(view, 150)
    assert has_element?(view, ".med-source img")
    refute has_element?(view, "[value=confirm]")

    view
    |> form("#med-review form", %{fields: %{product: "Example"}})
    |> render_submit(%{"decision" => "answer"})

    {:ok, reopened, _} = live(conn, path)
    assert has_element?(reopened, "#clarification")
    assert has_element?(reopened, ".row-cells", "Bread")
    reopened |> form("#med-review form") |> render_submit(%{"decision" => "unclear"})
    refute has_element?(reopened, "#clarification")
    assert has_element?(reopened, "[value=confirm]")
    assert has_element?(reopened, "input[name='fields[product]'][value=Example]")
    refute has_element?(reopened, "#patient")
  end

  defp wait_for_question(view, 0), do: assert(has_element?(view, "#clarification"))

  defp wait_for_question(view, n) do
    unless has_element?(view, "#clarification") do
      Process.sleep(100)
      wait_for_question(view, n - 1)
    end
  end

  test "the plan interface checks the actor and loads images only on request", %{token: token} do
    {:ok, plan} = Medication.open_files([@image], actor: token)
    assert {:error, _} = Medication.get_plan(plan.id, actor: nil, load: [:images])
    assert {:ok, %{images: %Ash.NotLoaded{}}} = Medication.get_plan(plan.id, actor: token)
    assert {:ok, %{images: bytes}} = Medication.get_plan(plan.id, actor: token, load: [:images])
    assert is_binary(bytes)
  end

  test "open files without OCR and page through protected images and PDFs", %{
    token: token,
    conn: conn
  } do
    refute Ash.can?({Plan, :read}, nil)
    assert {:error, _} = Medication.open_files(["bad image"], actor: token)
    assert {:ok, plan} = Medication.open_files([@image, @pdf], actor: token)
    assert Plan.items(plan) == []
    path = "/medication/#{plan.id}/image/3"
    assert response(get(build_conn(), path), 404) == ""
    preview = get(conn, path)
    assert <<255, 216, _::binary>> = response(preview, 200)
    assert Plug.Conn.get_resp_header(preview, "x-page-count") == ["3"]
    assert Plug.Conn.get_resp_header(preview, "x-page-layout") == []
    assert response(get(conn, "/medication/#{plan.id}/image/4"), 404) == ""
    assert {:error, _} = Ash.get(Plan, plan.id, actor: "invalid")
    assert [[images, review]] = Repo.query!("SELECT images, review FROM medication_plans").rows
    refute String.contains?(images, Base.encode64(@image))
    refute String.contains?(review, "apples")
  end

  test "scan preview extracts only the requested pixels from the optimized page", %{
    conn: conn,
    token: token
  } do
    {:ok, plan} = Medication.open_files([@image], actor: token)
    path = "/medication/#{plan.id}/image/1"

    for suffix <- ["crop=0+0+2+1", "crop=-1+0+1+1", "crop=invalid", "crop[]=0"] do
      assert get(conn, path <> "?" <> suffix).status == 404
    end

    {:ok, original} = Vix.Vips.Image.new_from_buffer(@image)

    url =
      Aldercove.Web.MedicationController.preview_url(
        plan.id,
        1,
        %{Aldercove.Scanning.Adjustment.default() | "mode" => "auto"},
        [0.25, 0.5, 0.5, 0.25]
      )

    assert get(build_conn(), url).status == 404
    bytes = get(conn, url) |> response(200)
    {:ok, cropped} = Vix.Vips.Image.new_from_buffer(bytes)
    assert Vix.Vips.Image.width(cropped) * 2 == Vix.Vips.Image.width(original)
    assert Vix.Vips.Image.height(cropped) * 4 == Vix.Vips.Image.height(original)
  end

  test "a tab with the old scanner script reloads the same medication case once", %{
    token: token,
    conn: conn
  } do
    {:ok, plan} = Medication.open_files([@image], actor: token)
    path = "/workspace/medication/#{plan.id}"
    reload = path <> "?reload=1"
    stale = put_connect_params(conn, %{"_mount_attempts" => 0})
    assert {:error, {:redirect, %{to: ^reload}}} = live(stale, path)
    assert {:ok, _, _} = live(stale, reload)

    current =
      "/app.js?vsn=" <>
        Base.url_encode64(:crypto.hash(:sha256, File.read!("priv/static/app.js")), padding: false)

    fresh =
      put_connect_params(conn, %{
        "_mount_attempts" => 0,
        "_track_static" => ["http://localhost:4000" <> current]
      })

    {:ok, view, html} = live(fresh, path)
    assert html =~ "phx-track-static"
    assert has_element?(view, "[data-url='/medication/#{plan.id}/image/1']")
  end

  test "page settings are private, replaceable and removed with the case", %{token: token} do
    {:ok, plan} = Medication.open_files([@image], actor: token)
    view = Aldercove.Scanning.Adjustment.default()
    assert {:error, _} = Medication.remember_page(plan.id, 1, view, actor: nil)
    assert {:error, _} = Medication.remember_page(plan.id, 1, %{}, actor: token)
    assert {:ok, _} = Medication.remember_page(plan.id, 1, view, actor: token)
    changed = %{view | "turn" => 1}
    assert {:ok, _} = Medication.remember_page(plan.id, 1, changed, actor: token)
    assert %{1 => ^changed} = Aldercove.Medication.PageView.load(plan.id, token)
    assert [[settings]] = Repo.query!("SELECT settings FROM medication_page_views").rows
    refute String.contains?(settings, "turn")
    assert :ok = Ash.destroy(plan, action: :delete, actor: token)
    assert [] == Repo.query!("SELECT page FROM medication_page_views").rows
  end

  test "original pages are navigable during optimization and reopen optimized before cropping", %{
    token: token,
    conn: conn
  } do
    {:ok, plan} = Medication.open_files([@pdf], actor: token)
    path = "/workspace/medication/#{plan.id}"
    {:ok, view, _} = live(conn, path)
    html = render_hook(view, "loaded", %{id: plan.id, page: 1, count: 2})
    assert html =~ "Straightening"
    assert has_element?(view, ".pager button:last-child:not([disabled])")
    view |> element(".pager button:last-child") |> render_click()
    assert has_element?(view, "[data-url='/medication/#{plan.id}/image/2']")
    render_hook(view, "loaded", %{id: plan.id, page: 2, count: 2})
    view |> element(".pager button:first-child") |> render_click()
    assert has_element?(view, ".pager", "1 / 2")
    # Each page starts a separate task after the preceding page completes.
    for _ <- 1..2, do: render_async(view, 30000)

    assert %{1 => %{"mode" => "auto"}, 2 => %{"mode" => "auto"}} =
             Aldercove.Medication.PageView.load(plan.id, token)

    {:ok, reopened, _} = live(conn, path)
    assert has_element?(reopened, "[data-url*='/image/1?mode=auto']")
    render_hook(reopened, "loaded", %{id: plan.id, page: 1, count: 2})
    refute has_element?(reopened, "[data-optimizing=true]")
    reopened |> element(".pager button:last-child") |> render_click()
    assert has_element?(reopened, "[data-url*='/image/2?mode=auto']")
  end

  test "preparing one page again still scans all pages and preserves manual entries", %{
    conn: conn,
    token: token
  } do
    {:ok, plan} = Medication.open_files([@image, @image], actor: token)

    rows =
      for page <- [1, 2],
          do: %{"text" => "old #{page}", "source" => %{"page" => page, "box" => [0, 0, 1, 1]}}

    manual = %{"text" => "manual", "source" => %{"page" => 1}}
    {:ok, plan} = Medication.save_selection(plan, rows ++ [manual], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    view |> element("button[phx-click=select]") |> render_click()
    render_hook(view, "loaded", %{id: plan.id, page: 1, count: 2})
    stage(view, "image")
    view |> element("button[phx-click=rescan_page]") |> render_click()
    render_async(view, 30000)
    assert has_element?(view, "[data-url*='mode=auto']")
    stage(view, "scan")
    refute has_element?(view, ".reading", "old 1")
    assert has_element?(view, ".reading", "old 2")
    assert has_element?(view, ".reading", "manual")
    stage(view, "crop")
    assert has_element?(view, "rect.crop-outline[width='1'][height='1']")
    view |> element("[phx-click=read_crop]") |> render_click()

    for _ <- 1..2, do: render_async(view, 30000)
    assert has_element?(view, ".reading[data-page='1']", "Bread")
    assert has_element?(view, ".reading[data-page='2']", "Bread")

    assert has_element?(
             view,
             ".scan-options [phx-click=read_crop][data-confirm]",
             "Rescan all pages"
           )

    view |> element("#review-lines") |> render_submit()
    assert has_element?(view, ".med-row", "manual")
    refute has_element?(view, ".med-row", "old 2")
    refute has_element?(view, ".med-row", "old 1")
  end

  test "manual entries use the same editor without an image", %{conn: conn, token: token} do
    {:ok, plan} = Medication.open_files([@image], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    view |> element(".plain[phx-value-step=scan]") |> render_click()
    view |> element("#review-lines .add") |> render_click()
    refute has_element?(view, "#result-editor img")
    view |> form("#edit-reading", %{text: "Manual result"}) |> render_submit()
    assert has_element?(view, "#item-0", "Manual result")
    refute has_element?(view, "#item-1")
    view |> element("#review-lines") |> render_submit()
    assert has_element?(view, ".med-row", "Manual result")
  end

  test "only uncertain or disputed OCR cells get a check label", %{token: token, conn: conn} do
    {:ok, plan} = Medication.open_files([@image], actor: token)
    box = [0, 0, 1, 1]

    cells =
      for {text, score, disputed} <- [
            {"low", 33.9, false},
            {"clear", 95, false},
            {"mixed", 88, true},
            {"old", nil, false},
            {"moderate", 63, false}
          ] do
        %{"text" => text, "box" => box, "confidence" => score, "disputed" => disputed}
      end

    row = %{
      "text" => "low clear mixed old moderate",
      "source" => %{"page" => 1, "box" => box},
      "cells" => cells
    }

    {:ok, plan} = Medication.save_selection(plan, [row], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    view |> element("button[phx-click=select]") |> render_click()
    assert has_element?(view, "#item-0 .ocr-check", "Check")
    refute has_element?(view, "#item-0-1 .ocr-check")
    assert has_element?(view, "#item-0-2 .ocr-check")
    refute has_element?(view, "#item-0-3 .ocr-check")
    refute has_element?(view, "#item-0-4 .ocr-check")
    assert has_element?(view, "#item-0-4 .ocr-uncertain", "moderate")
    refute has_element?(view, "#item-0-1 .ocr-uncertain")
    open_result(view, "0-2")
    assert has_element?(view, "#result-editor .ocr-score", "88/100")
    assert has_element?(view, "#result-editor .ocr-score", "The OCR models disagree.")
    view |> form("#edit-reading", %{text: "corrected"}) |> render_submit()
    refute has_element?(view, "#item-0-2 .ocr-check")
    open_result(view, "0")
    view |> element("[phx-click=cancel_result]") |> render_click()
    assert has_element?(view, "#item-0 .ocr-check")
    open_result(view, "0")
    view |> form("#edit-reading") |> render_submit()
    refute has_element?(view, "#item-0 .ocr-check")
    assert has_element?(view, "#item-0-4 .ocr-uncertain")
    view |> element("#review-lines") |> render_submit()
    view |> element("button[phx-click=select]") |> render_click()
    refute has_element?(view, "#item-0 .ocr-check")
    open_result(view, "0")
    assert has_element?(view, "#result-editor .ocr-score", "33/100")
  end

  test "disputed readings retain both scores until a new reading replaces them", %{
    token: token,
    conn: conn
  } do
    {:ok, plan} = Medication.open_files([@image], actor: token)

    choices = [
      %{"text" => "original", "language" => "de", "confidence" => 22.8},
      %{"text" => "retry", "language" => "en+de", "confidence" => 81.7}
    ]

    box = [0, 0, 1, 1]

    cell = %{
      "text" => "retry",
      "box" => box,
      "confidence" => 81.7,
      "disputed" => true,
      "choices" => choices
    }

    row = %{"text" => "retry", "source" => %{"page" => 1, "box" => box}, "cells" => [cell]}
    {:ok, plan} = Medication.save_selection(plan, [row], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    view |> element("button[phx-click=select]") |> render_click()
    open_result(view, "0")
    assert has_element?(view, ".ocr-choice[value=original]", "German · 22/100")
    assert has_element?(view, ".ocr-choice[value=retry]", "English + German · 81/100")
    view |> element("#result-editor .reread") |> render_click()
    render_async(view, 10000)
    assert_push_event(view, "reading_updated", %{text: _})
    refute has_element?(view, ".ocr-choice")
    view |> element("[phx-click=cancel_result]") |> render_click()
    open_result(view, "0")
    assert has_element?(view, ".ocr-choice[value=original]")
  end

  test "an unreadable page keeps its previous result with a warning", %{token: token, conn: conn} do
    alias Vix.Vips.{Image, Operation}

    {:ok, blank} =
      Operation.black!(400, 150) |> Operation.invert!() |> Image.write_to_buffer(".png")

    {:ok, plan} = Medication.open_files([blank], actor: token)
    row = %{"text" => "previous", "source" => %{"page" => 1, "box" => [0, 0, 1, 1]}}
    {:ok, plan} = Medication.save_selection(plan, [row], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    view |> element("button[phx-click=select]") |> render_click()
    render_hook(view, "loaded", %{id: plan.id, page: 1, count: 1})
    view |> element(".scan-options [phx-click=read_crop]") |> render_click()
    render_async(view, 15000)
    assert has_element?(view, "#item-0", "previous")
    assert has_element?(view, "[role=status]", "Previous entries on this page were kept.")
    refute has_element?(view, "#item-1")
  end

  test "headings stay in the scan while review targets the first medication", %{
    token: token,
    conn: conn
  } do
    {:ok, empty} = Medication.open_files([@image], actor: token)
    source = %{"page" => 1}
    header = %{"text" => "Wirkstoff Dosierung", "source" => source, "header" => true}
    entry = %{"text" => "Example", "source" => source}
    assert {:error, _} = Medication.save_selection(empty, [header], actor: token)
    {:ok, plan} = Medication.save_selection(empty, [header, entry], actor: token)
    assert {:error, _} = Medication.review(plan, 0, %{}, "exclude", actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    assert has_element?(view, ".med-row", "1. Example")
    refute has_element?(view, ".med-row", "Wirkstoff")

    render_hook(view, "review", %{
      "fields" => %{"product" => "Example", "dose" => "test"},
      "decision" => "confirm"
    })

    updated = Ash.get!(Plan, plan.id, actor: token)
    assert [^header, %{"decision" => "confirm"}] = Plan.items(updated)

    assert {:ok, _} =
             Medication.assign_patient(updated, "Test Person", "2001-02-01", true, actor: token)
  end

  test "review and patient gates survive edits and stale writes", %{token: token, conn: conn} do
    {:ok, empty} = Medication.open_files([@image], actor: token)

    {:ok, rows} =
      Aldercove.Medication.Recognize.recognize(
        empty.id,
        1,
        %{"left" => 0, "top" => 0, "right" => 1, "bottom" => 1},
        token
      )

    {:ok, plan} = Medication.save_selection(empty, rows, actor: token)
    assert {:error, _} = Medication.review(plan, 0, %{}, "confirm", actor: token)
    values = %{"product" => "Example", "dose" => "example text"}
    assert {:ok, first} = Medication.review(plan, 0, values, "confirm", actor: token)
    assert {:error, _} = Medication.review(plan, 1, %{}, "exclude", actor: token)
    {:ok, second} = Medication.review(first, 1, %{}, "unclear", actor: token)

    assert {:error, _} =
             Medication.assign_patient(second, "Test Person", "2001-02-01", true, actor: token)

    {:ok, ready} = Medication.review(second, 1, %{}, "exclude", actor: token)

    assert {:error, _} =
             Medication.assign_patient(ready, "Test Person", "2001-02-01", false, actor: token)

    assert {:error, _} =
             Medication.assign_patient(ready, "Test Person", "bad", true, actor: token)

    assert {:ok, assigned} =
             Medication.assign_patient(ready, "Test Person", "2001-02-01", true, actor: token)

    refute String.contains?(assigned.patient, "Test Person")

    assert [[1]] =
             Repo.query!("SELECT count(*) FROM events WHERE operation = 'plan_assigned'").rows

    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    assert has_element?(view, "#med-print", "Test Person")
    assert has_element?(view, "#med-print td", "Example")
    refute has_element?(view, "#med-print", "Bread")
    [first, second] = Plan.items(assigned) |> Enum.with_index(&Map.put(&1, "original_index", &2))

    {:ok, same} =
      Medication.save_selection(assigned, [Map.put(first, "checked", true), second], actor: token)

    assert [%{"decision" => "confirm", "checked" => true}, _] = Plan.items(same)
    assert Plan.patient(same) == Plan.patient(assigned)

    {:ok, changed} =
      Medication.save_selection(same, [Map.put(first, "text", "Correction"), second],
        actor: token
      )

    assert [corrected, excluded] = Plan.items(changed)
    refute corrected["decision"]
    assert excluded["decision"] == "exclude"
    refute Plan.patient(changed)
    {:ok, revised} = Medication.review(changed, 0, %{}, "add", actor: token)
    refute Plan.patient(revised)
    refute Plan.ready?(Plan.items(revised))
  end

  test "scanner inbox opens directly in the shared selection editor", %{conn: conn, token: token} do
    {:ok, id} = Aldercove.Scanning.receive_file("scan.pdf", @pdf, token)
    {:ok, home, _} = live(conn, "/workspace/medication")
    assert has_element?(home, "#med-inbox button", "scan.pdf")
    home |> element("#med-inbox button[phx-click=scan][phx-value-id='#{id}']") |> render_click()
    {path, _} = assert_redirect(home, 10000)
    {:ok, view, _} = live(conn, path)
    plan_id = List.last(String.split(path, "/"))
    render_hook(view, "loaded", %{id: plan_id, page: 1, count: 2})
    render_async(view, 30000)
    assert has_element?(view, "[data-url*='mode=auto']")
    assert has_element?(view, ".pager", "1 / 2")
    refute has_element?(view, "rect[data-item]")
    rect = %{"left" => 0, "top" => 0, "right" => 1, "bottom" => 0.5}
    stage(view, "crop")
    assert has_element?(view, ".scan-actions [phx-click=read_crop]", "Next page")
    read_crop(view, %{id: plan_id, page: 1, rect: rect})
    assert has_element?(view, "#review[data-stage=image][data-page='2']")
    refute has_element?(view, "#review-lines")
    render_hook(view, "loaded", %{id: plan_id, page: 2, count: 2})
    render_async(view, 30000)
    stage(view, "crop")
    view |> element(".pager button:first-child") |> render_click()
    render_hook(view, "loaded", %{id: plan_id, page: 1, count: 2})

    assert has_element?(
             view,
             "#review[data-stage=crop] #preview-1 rect.crop-outline[height='0.5']"
           )

    view |> element(".pager button:last-child") |> render_click()
    render_hook(view, "loaded", %{id: plan_id, page: 2, count: 2})
    assert has_element?(view, "#review[data-stage=crop] #preview-2 .crop-frame")
    assert has_element?(view, ".scan-actions [phx-click=read_crop]", "Scan all pages")
    view |> element("[phx-click=read_crop]") |> render_click()
    for _ <- 1..2, do: render_async(view, 30000)
    assert has_element?(view, "#review[data-stage=scan][data-busy=false]")
    refute has_element?(view, ".pager")
    assert has_element?(view, "#preview-1 rect.crop-outline[height='0.5']")
    assert has_element?(view, "#preview-2 rect.crop-outline[height='1']")
    assert has_element?(view, "#item-1", "Second line of text.")
    assert has_element?(view, "#preview-1 rect[data-item=item-1]")
    assert has_element?(view, "#preview-2 rect[data-item=item-2]")
    assert has_element?(view, "#scan-divider[role=separator]")
    view |> element("[phx-click=toggle_images]") |> render_click()
    assert has_element?(view, "#review[data-hidden=true] #item-1")
    view |> element("[phx-click=toggle_images]") |> render_click()
    refute has_element?(view, ".layout-tools")
    view |> element("#preview-2 [phx-click=edit_lines]", "Edit") |> render_click()
    assert has_element?(view, "dialog#line-editor[data-page='2'] .layout-tools")
    assert has_element?(view, "#line-editor [phx-value-tool=columns]")
    view |> element("#line-editor [phx-click=cancel_lines]") |> render_click()
    refute has_element?(view, "#line-editor")
    assert has_element?(view, "#review[data-page='2'] #preview-1")
    correct(view, "0", "old correction")
    correct(view, "4", "old correction")
    assert has_element?(view, "#item-0", "old correction")
    assert has_element?(view, "#item-4", "old correction")
    view |> element(".scan-options [phx-click=read_crop]") |> render_click()
    for _ <- 1..2, do: render_async(view, 30000)
    refute has_element?(view, ".reading", "old correction")
    assert has_element?(view, "#item-1[data-page='1']", "Second line of text.")
    assert has_element?(view, "#item-4[data-page='2']")
    refute has_element?(view, "#item-5")
    view |> element("#review-lines") |> render_submit()
    assert has_element?(view, "#med-review")
    assert has_element?(view, ".med-source img[src*='crop=']")
    view |> element("button[phx-click=select]") |> render_click()
    assert has_element?(view, "#item-1", "Second line of text.")
  end

  test "a column feeds several editable fields across rows and requires fresh confirmation", %{
    conn: conn,
    token: token
  } do
    {:ok, plan} = Medication.open_files([@image], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    render_hook(view, "loaded", %{id: plan.id, page: 1, count: 1})
    render_async(view, 30000)
    stage(view, "crop")
    view |> element("[phx-click=read_crop]") |> render_click()
    render_async(view, 15000)

    for {key, slot} <- [{"product", "0"}, {"strength", "1"}] do
      view
      |> element("#map-0-0-#{slot}-options [phx-value-field=#{key}]")
      |> render_click()

      assert has_element?(
               view,
               "#map-0-0-#{slot}-options [phx-value-field=#{key}][aria-pressed=true]"
             )

      assert has_element?(view, "#map-0-1-0-options [phx-value-field=#{key}][disabled]")
    end

    refute has_element?(view, "#items input")
    open_result(view, "1")
    assert has_element?(view, ~s(input[name="parts[product]"]))
    assert has_element?(view, ~s(input[name="parts[strength]"]))
    view |> form("#edit-reading", %{parts: %{product: "Example"}}) |> render_submit()
    assert has_element?(view, "#items small", "Example")

    view |> element("#review-lines") |> render_submit()
    view |> element("[phx-click=row][phx-value-index='1']") |> render_click()
    assert has_element?(view, ~s(input[name="fields[product]"][value="Example"]))

    render_hook(view, "review", %{
      "fields" => %{"product" => "Example", "dose" => "as written"},
      "decision" => "confirm"
    })

    assert has_element?(view, ".med-row[aria-current=true]", "Confirmed")
    view |> element("button[phx-click=select]") |> render_click()

    open_result(view, "1")
    view |> form("#edit-reading", %{parts: %{product: "Corrected"}}) |> render_submit()
    view |> element("#review-lines") |> render_submit()
    assert has_element?(view, "[phx-click=row][phx-value-index='1']", "Pending")
  end

  test "rescanning a page replaces every previous crop on that page", %{
    conn: conn,
    token: token
  } do
    {:ok, plan} = Medication.open_files([@image], actor: token)

    rows =
      for {id, box} <- [{"first", [0, 0, 1, 1]}, {"second", [0.1, 0.5, 0.4, 0.25]}] do
        %{"text" => id, "source" => %{"page" => 1, "box" => box}, "crop" => box, "crop_id" => id}
      end

    {:ok, plan} = Medication.save_selection(plan, rows, actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    view |> element("button[phx-click=select]") |> render_click()
    render_hook(view, "loaded", %{id: plan.id, page: 1, count: 1})
    render_hook(view, "focus_crop", %{index: "1"})
    assert has_element?(view, "rect[data-item=item-1]")
    refute has_element?(view, "rect[data-item=item-0]")
    render_hook(view, "focus_crop", %{index: "0"})
    view |> element(".scan-options [phx-click=read_crop]") |> render_click()
    render_async(view, 15000)
    assert has_element?(view, "#item-1", "Bread")
    refute has_element?(view, "#item-2")
  end

  test "the Scan tab rereads the complete crop and preserves its layout", %{
    conn: conn,
    token: token
  } do
    alias Vix.Vips.{Image, Operation}
    {:ok, table} = Image.new_from_buffer(@image)
    page = Operation.embed!(table, 500, 180, 2000, 720, extend: :VIPS_EXTEND_WHITE)
    {:ok, png} = Image.write_to_buffer(page, ".png")
    {:ok, plan} = Medication.open_files([png], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{plan.id}")
    refute has_element?(view, ".layout-tools")
    render_hook(view, "loaded", %{id: plan.id, page: 1, count: 1})
    render_async(view, 30000)
    refute has_element?(view, "line.separator")
    refute has_element?(view, "#grouping")
    view |> element("[phx-click=advanced]") |> render_click()
    assert has_element?(view, "#review[data-stage=image] .adjustments")
    refute has_element?(view, "#review-lines")
    refute has_element?(view, ".crop-frame")
    view |> element(".scan-actions [phx-value-step=crop]") |> render_click()
    assert has_element?(view, "#review[data-stage=crop]")
    refute has_element?(view, ".adjustments")
    refute has_element?(view, "#review-lines")
    rect = %{"left" => 0.25, "top" => 0.25, "right" => 0.75, "bottom" => 0.75}
    assert has_element?(view, "rect.crop-outline[width='1'][height='1']")
    refute has_element?(view, "[phx-click=whole_page]")
    assert has_element?(view, ".crop-frame [data-edge=se]")
    render_hook(view, "adjust_crop", %{id: plan.id, page: 1, rect: rect})
    assert has_element?(view, "rect.crop-outline[width='0.5']")
    refute has_element?(view, "rect[data-item]")
    refute has_element?(view, "[phx-click=zoom_crop]")
    refute has_element?(view, "[data-url*='crop=']")
    view |> element("[phx-click=read_crop]") |> render_click()
    render_async(view, 10000)
    assert has_element?(view, "[data-url*='crop=0.25+0.25+0.5+0.5']")
    assert has_element?(view, ".page-image svg[viewBox='0.25 0.25 0.5 0.5']")
    refute has_element?(view, "[phx-click=zoom_crop]")
    assert has_element?(view, "line[data-axis=rows][x1='0.25'][x2='0.75']")
    assert has_element?(view, "line[data-axis=columns][y1='0.25'][y2='0.75']")
    assert has_element?(view, "#item-1", "Bread")
    refute has_element?(view, ".adjust-box")
    assert has_element?(view, "#item-1-1", "Two")
    assert has_element?(view, "rect[data-item=item-1-1]")

    assert has_element?(view, "#review[data-stage=scan] #review-lines")
    view |> element("#preview-1 [phx-click=edit_lines]") |> render_click()
    refute has_element?(view, "#line-editor [phx-value-tool=remove]")
    refute has_element?(view, "#preview-1 .remove-line")

    for {axis, label} <- [{"rows", "row"}, {"columns", "column"}] do
      selector = "#line-editor line[data-axis=#{axis}]"

      count = fn ->
        render(view) |> LazyHTML.from_document() |> LazyHTML.query(selector) |> Enum.count()
      end

      before = count.()
      view |> element("#line-editor [aria-label='Remove #{label} line 1']") |> render_click()
      assert count.() == before - 1
      assert has_element?(view, "#preview-1 line[data-axis=#{axis}]")
    end

    view |> element("#line-editor [phx-click=clear_lines]") |> render_click()
    refute has_element?(view, "#line-editor line.separator")
    assert has_element?(view, "#preview-1 line.separator")
    view |> element("#line-editor [phx-click=cancel_lines]") |> render_click()
    view |> element("#preview-1 [phx-click=edit_lines]") |> render_click()
    assert has_element?(view, "#line-editor line.separator")
    view |> element("#line-editor [phx-click=clear_lines]") |> render_click()
    view |> element("#line-editor [phx-click=apply_lines]") |> render_click()
    render_async(view, 15000)
    refute has_element?(view, "#line-editor")
    refute has_element?(view, "#preview-1 line.separator")
    refute has_element?(view, ".crop-frame")
    stage(view, "crop")
    render_hook(view, "adjust_crop", %{id: plan.id, page: 1, rect: %{rect | "top" => 0.24}})
    refute has_element?(view, "#review-lines")
    refute has_element?(view, "line.separator")
    assert has_element?(view, "[phx-click=read_crop][data-confirm]")
    view |> element("[phx-click=read_crop]") |> render_click()
    render_async(view, 10000)
    assert has_element?(view, "#item-1", "Bread")
    refute has_element?(view, "#item-2")
    refute has_element?(view, "[phx-click=new_crop]")

    assert has_element?(
             view,
             ".scan-options [phx-click=read_crop][data-confirm]",
             "Scan again"
           )

    refute has_element?(view, "#items textarea")
    open_result(view, "1-1")
    assert has_element?(view, "#result-editor img[src*='crop=']:not([src*='mode=auto'])")
    assert has_element?(view, "#reading-text", "Two")
    view |> element("[phx-click=cancel_result]") |> render_click()
    refute has_element?(view, "#result-editor")
    assert has_element?(view, "#item-1-1", "Two")
    correct(view, "0", "Changed")
    correct(view, "1-1", "Changed")
    assert has_element?(view, "#item-0", "Changed")
    assert has_element?(view, "#item-1-1", "Changed")
    view |> element(".scan-options [phx-click=read_crop]") |> render_click()
    render_async(view, 15000)
    assert has_element?(view, "#review[data-stage=scan] #item-0", "Fresh apples")
    assert has_element?(view, "#item-1-1", "Two")
    refute has_element?(view, "#item-2")
    refute has_element?(view, "[phx-click=toggle_header]")
    assert has_element?(view, "line[data-axis=columns][y1='0.24'][y2='0.75']")

    correct(view, "0", "Fresh apples from the farm")
    correct(view, "1-1", "Three")

    assert has_element?(view, "#item-1-1", "Three")
    assert has_element?(view, "#item-1", "Bread")
    view |> element("#review-lines") |> render_submit()
    assert has_element?(view, "#med-review")
    assert has_element?(view, ".med-source img[src*='crop=']")
    view |> element("button[phx-click=select]") |> render_click()
    assert has_element?(view, "#item-1-1", "Three")
    assert has_element?(view, "[data-url*='crop=']")
    open_result(view, "1-1")
    html = view |> element("#result-editor .reread") |> render_click() |> LazyHTML.from_document()
    assert Enum.any?(LazyHTML.query(html, "#edit-reading[aria-busy=true] .reread:disabled"))

    refute Enum.any?(
             LazyHTML.query(html, ".scan-panel > [role=status], #review-lines[aria-busy=true]")
           )

    render_async(view, 10000)
    assert_push_event(view, "reading_updated", %{text: text})
    assert text == "Two"
    assert has_element?(view, "#result-editor #reading-text")
    assert has_element?(view, "#item-1-1", "Three")
    view |> form("#edit-reading", %{text: text}) |> render_submit()
    assert has_element?(view, "#item-1-1", "Two")
    assert has_element?(view, "#item-1", "Bread")
  end

  test "only named columns supply draft fields, even when a cell is empty" do
    words =
      for {row, col, text} <- [
            {1, 1, "Präparat"},
            {1, 2, "Stärke"},
            {1, 3, "Dosierung"},
            {2, 1, "Example"},
            {2, 3, "Text"}
          ] do
        %{text: text, cell: [row, col]}
      end

    rows = [%{"text" => "header"}, %{"text" => "Example Text"}]
    assert [_, %{"fields" => fields}] = Aldercove.Medication.Recognize.fields(rows, words)
    assert fields == %{"product" => "Example", "dose" => "Text"}
    assert rows == Aldercove.Medication.Recognize.fields(rows, tl(words))
  end

  test "a missing strength stays blank between separate product and dosage readings" do
    words =
      for {row, col, text} <- [
            {0, 0, "Präparat"},
            {0, 1, "Stärke"},
            {0, 2, "Dosierung"},
            {1, 0, "Example"},
            {1, 2, "Text"}
          ] do
        %{
          "text" => text,
          "confidence" => 95,
          "cell" => [row * 20, col * 40],
          "bounds" => [row * 20, col * 40, row * 20 + 20, col * 40 + 40]
        }
      end

    data = %{
      "words" => words,
      "columns" => [[0, 40], [40, 80], [80, 120]],
      "origin" => [0, 0, 120, 40]
    }

    [_, row] =
      Aldercove.Medication.Recognize.prefill(
        [%{"text" => "header"}, %{"text" => "Example Text"}],
        data
      )

    assert Enum.map(row["cells"], & &1["text"]) == ["Example", "", "Text"]
    assert Enum.map(row["cells"], & &1["field"]) == ["product", "strength", "dose"]
    assert row["fields"] == %{"product" => "Example", "dose" => "Text"}

    edited =
      row
      |> Aldercove.Medication.Draft.edit_text(1, "value")
      |> Aldercove.Medication.Draft.edit_text(2, "Corrected")

    assert edited["fields"] == %{
             "product" => "Example",
             "strength" => "value",
             "dose" => "Corrected"
           }
  end

  @tag :tmp_dir
  test "local package suggestions prefer N3 only among equally close matches", %{tmp_dir: dir} do
    path = Path.join(dir, "catalog.tsv")
    File.write!(path, "00000001\tExample A\tN1\n00000002\tExample B\tN3\n")

    assert [
             %{product: "Example B", package: "Example B · N3 · PZN 00000002"},
             %{product: "Example A", package: "Example A · N1 · PZN 00000001"}
           ] =
             Catalog.search("Exampel", path)

    assert [%{package: "Example A · N1 · PZN 00000001"}] = Catalog.search("00000001", path)
  end
end
