defmodule Aldercove.ScanningTest do
  use ExUnit.Case
  import Ash.Signals.Test
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  import Plug.Conn
  alias Aldercove.{Repo, Identity, Scanning}
  alias Aldercove.Scanning.{Document, OCR, Page, RecognitionAgent}
  @endpoint Aldercove.Web.Endpoint
  @scan_png File.read!(Path.join(__DIR__, "fixtures/selection.png"))
  @area %{"left" => 0.0, "top" => 0.0, "right" => 1.0, "bottom" => 0.5}

  setup do
    for table <- ~w(scan_documents sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    previous = Application.get_env(:aldercove, :scanner_token)
    scanner = Aldercove.Secrets.token()
    Application.put_env(:aldercove, :scanner_token, scanner)
    on_exit(fn -> Application.put_env(:aldercove, :scanner_token, previous) end)
    {:ok, code} = Identity.setup()
    email = "review@example.org"
    password = "a temporary password"
    {:ok, _} = Identity.redeem(code, email, password)
    {:ok, admin} = Identity.sign_in(email, password)
    %{scanner: scanner, admin: admin, conn: init_test_session(build_conn(), %{"token" => admin})}
  end

  defp upload(key, bytes) do
    build_conn()
    |> put_req_header("authorization", "Bearer " <> key)
    |> put_req_header("content-type", "application/octet-stream")
    |> put_req_header("x-filename", "scan.png")
    |> post("/api/scans", bytes)
  end

  test "device uploads remain private without standalone scanner routes", %{
    scanner: key,
    admin: admin,
    conn: conn
  } do
    bytes = "<script>alert('never inline')</script>"
    assert response(upload("invalid", bytes), 401) == ""
    assert response(upload(admin, bytes), 401) == ""
    assert %{"id" => id} = json_response(upload(key, bytes), 201)
    assert {:error, _} = Scanning.fetch(id, {:scanner, key}, :original)
    assert {:error, _} = Scanning.fetch(id, nil, :transcript)
    assert get(build_conn(), "/scans/#{id}/original").status == 404
    assert get(conn, "/scans/#{id}/page/1").status == 404
    assert get(conn, "/scans/#{id}/original").status == 404
    Application.delete_env(:aldercove, :scanner_token)
    assert response(upload(key, bytes), 401) == ""
    assert [[name, cipher]] = Repo.query!("SELECT filename,original FROM scan_documents").rows
    refute name == "scan.png"
    refute cipher == bytes
  end

  test "scanner signals audit uploads and reviews and refresh Activity", %{
    admin: admin,
    scanner: key,
    conn: conn
  } do
    {:ok, activity, _} = live(conn, "/workspace/settings/activity")
    render_async(activity)
    {:ok, %{id: actor}} = Identity.current(admin)
    Phoenix.PubSub.subscribe(Aldercove.PubSub, "scans")

    {:ok, id} =
      assert_emits_signal(Scanning.Signals, :document_received, %{}, fn ->
        Scanning.receive_file("private.txt", "secret contents", {:scanner, key})
      end)

    assert_receive :scans_changed
    render(activity)
    render_async(activity)
    assert has_element?(activity, "#activity .gervaz-row", "Document received")
    assert has_element?(activity, "#activity .gervaz-row", "Scanner")
    assert has_element?(activity, ".activity-reference summary", "private.txt")
    assert has_element?(activity, ".activity-reference code", id)
    refute render(activity) =~ "secret contents"
    {:ok, doc} = Scanning.fetch(id, admin, :transcript)

    assert {:ok, _} =
             assert_emits_signal(Scanning.Signals, :review_saved, %{document_id: ^id}, fn ->
               Scanning.save_review(doc, ["private line"], actor: admin)
             end)

    assert_receive :scans_changed
    entries = Ash.read!(Aldercove.Event, actor: admin) |> Enum.filter(&(&1.subject_id == id))
    assert length(entries) == 2
    assert Enum.any?(entries, &(&1.operation == :document_received and is_nil(&1.actor_id)))
    assert Enum.any?(entries, &(&1.operation == :review_saved and &1.actor_id == actor))

    assert {:error, _} =
             Ash.create(Aldercove.Event, %{subject_id: id}, action: :record_upload, actor: admin)

    {:ok, browser_id} = Scanning.receive_file("browser.txt", "data", admin)

    assert Enum.any?(
             Ash.read!(Aldercove.Event, actor: admin),
             &(&1.subject_id == browser_id and &1.actor_id == actor)
           )
  end

  test "failed scan audit rolls back and never broadcasts", %{admin: admin} do
    {:ok, id} = Scanning.receive_file("existing.txt", "original", admin)
    {:ok, original} = Scanning.fetch(id, admin, :transcript)
    Phoenix.PubSub.subscribe(Aldercove.PubSub, "scans")

    Repo.query!(
      "CREATE TRIGGER reject_scan BEFORE INSERT ON events BEGIN SELECT RAISE(ABORT, 'audit failed'); END"
    )

    try do
      assert {:error, _} = Scanning.receive_file("a.txt", "test", admin)
      assert [%{id: ^id}] = Ash.read!(Document, actor: admin)
      assert {:error, _} = Scanning.save_review(original, ["unsaved"], actor: admin)
      {:ok, unchanged} = Scanning.fetch(id, admin, :transcript)
      assert unchanged.version == original.version
      assert Document.lines(unchanged) == []
      refute_received :scans_changed
    after
      Repo.query!("DROP TRIGGER reject_scan")
    end
  end

  test "Jido resolves access at execution and keeps OCR results out of agent state", %{
    admin: token,
    scanner: key
  } do
    {:ok, id} = Scanning.receive_file("scan.png", @scan_png, {:scanner, key})
    params = %{id: id, page: 1, rect: @area}
    {:ok, context} = AshJido.ActorScope.caller_context(token, nil)
    assert %{ash: %{actor_ref: %{type: "session", id: ref}}} = context
    refute ref == token
    refute inspect(context) =~ token
    assert {:error, _} = Jido.Exec.run(Scanning.Jido.Recognize, params, %{})

    assert {:error, _} =
             Jido.Exec.run(Scanning.Jido.Recognize, params, %{ash: %{authorize?: false}})

    assert {:error, _} = RecognitionAgent.recognize(id, 1, @area, key)
    email = "restricted@example.org"
    password = "a temporary password"

    {:ok, invitation} =
      Aldercove.Account
      |> Ash.ActionInput.for_action(:invite_member, %{email: email}, actor: token)
      |> Ash.run_action()

    {:ok, _} = Identity.redeem(invitation, email, password)
    {:ok, member} = Identity.sign_in(email, password)
    assert {:error, _} = RecognitionAgent.recognize(id, 1, @area, member)

    assert {:error, _} = RecognitionAgent.recognize(id, 1, %{@area | "right" => 2}, token)

    server = Jido.whereis_agent(Aldercove.Agents, "scan-recognition")

    assert {:ok,
            [
              %{
                "text" => "First line of text.",
                "source" => %{"page" => 1, "box" => [_, y1, _, h]}
              },
              %{"text" => "Second line of text.", "source" => %{"box" => [_, y2, _, _]}}
            ]} =
             RecognitionAgent.recognize(id, 1, @area, token)

    assert y1 + h < y2 and y2 < 0.5
    assert Jido.AgentServer.snapshot(server).agent.state == %{}
    {:ok, doc} = Scanning.fetch(id, token, :transcript)
    assert Document.lines(doc) == []

    :ok = Identity.sign_out(token)
    {:ok, signal} = RecognitionAgent.recognize_signal(params)

    assert {:ok, %{status: :failed, reply: nil}} =
             Jido.AgentServer.call(server, signal, context: context)
  end

  test "a stopped OCR agent comes back without restarting Phoenix", %{admin: token} do
    {:ok, id} = Scanning.receive_file("selection.png", @scan_png, token)
    pid = Jido.whereis_agent(Aldercove.Agents, "scan-recognition")
    assert {:ok, _} = Jido.AgentServer.stop(pid)

    assert Enum.any?(1..100, fn _ ->
             Process.sleep(10)
             current = Jido.whereis_agent(Aldercove.Agents, "scan-recognition")
             is_pid(current) and current != pid
           end)

    assert {:ok, [_, _]} = RecognitionAgent.recognize(id, 1, @area, token)
  end

  test "PDF selections reuse the preview and recheck access", %{admin: token} do
    bytes = File.read!(Path.join(__DIR__, "fixtures/selection.pdf"))
    {:ok, id} = Scanning.receive_file("selection.pdf", bytes, token)
    assert {:ok, _, 2} = Page.preview(id, 1, token)
    assert {:ok, _, 2} = Scanning.PDFCache.fetch(bytes, 1, fn -> flunk("rendered twice") end)

    assert {:ok, [%{"source" => %{"page" => 1}}, %{"text" => "Second line of text."}]} =
             RecognitionAgent.recognize(id, 1, @area, token)

    assert {:error, :timeout} = Scanning.PDFCache.fetch(bytes, 2, fn -> {:error, :timeout} end)
    assert {:ok, _, 2} = Page.preview(id, 2, token)
    :ok = Identity.sign_out(token)
    assert {:error, _} = Page.recognize(id, 1, @area, token)
    assert {:error, _} = Page.recognize(id, 2, @area, token)
  end

  test "revoking a role through Ash closes the open medication inbox", %{admin: admin} do
    email = "scanner-viewer@example.org"
    password = "a temporary password"

    {:ok, code} =
      Aldercove.Account
      |> Ash.ActionInput.for_action(:invite_member, %{email: email}, actor: admin)
      |> Ash.run_action()

    {:ok, id} = Identity.redeem(code, email, password)

    {:ok, role} =
      Aldercove.Role
      |> Ash.ActionInput.for_action(
        :define_role,
        %{name: "Viewer", permissions: ["scans.view", "medication.review"]},
        actor: admin
      )
      |> Ash.run_action()

    args = %{id: id, kind: :member, role_ids: [role]}

    assign_roles =
      Ash.ActionInput.for_action(Aldercove.Account, :assign_roles, args, actor: admin)

    assert {:ok, _} = Ash.run_action(assign_roles)
    {:ok, member} = Identity.sign_in(email, password)
    conn = init_test_session(build_conn(), %{"token" => member})
    {:ok, view, _} = live(conn, "/workspace/medication")

    assert {:ok, _} =
             Aldercove.Account
             |> Ash.ActionInput.for_action(:assign_roles, %{args | role_ids: []}, actor: admin)
             |> Ash.run_action()

    assert_redirect(view, "/workspace")
    refute Ash.can?({Document, :inbox}, member)
  end

  test "an open inbox remains signed in until its session is revoked", %{conn: conn, admin: token} do
    {:ok, view, _} = live(conn, "/workspace/medication")
    send(view.pid, :check)
    assert has_element?(view, "#med-upload")
    Identity.sign_out(token)
    assert_redirect(view, "/")
  end

  test "recognition follows the profile and falls back to installed languages", %{
    conn: conn,
    admin: token
  } do
    assert {:ok, "de"} = Identity.set_language(token, "de")
    {:ok, %{id: id}} = Aldercove.Medication.open_files([@scan_png], actor: token)
    {:ok, view, _} = live(conn, "/workspace/medication/#{id}")
    render_hook(view, "loaded", %{id: id, page: 1, count: 1})
    render_async(view, 30000)
    view |> element("[phx-click=advanced]") |> render_click()
    view |> element(".scan-steps [phx-value-step=crop]") |> render_click()
    expected = if "de" in OCR.languages(), do: "de", else: "en"
    assert has_element?(view, "#ocr-language option[selected][value='#{expected}']")
    assert has_element?(view, "label[for=ocr-language]", "Erkennungssprache")
    render_hook(view, "ocr_options", %{"language" => "unknown"})
    assert has_element?(view, "#ocr-language option[selected][value='#{expected}']")

    assert {:error, _} =
             RecognitionAgent.recognize(id, 1, Map.put(@area, "language", "unknown"), token)
  end

  test "older reviews without coordinates remain readable" do
    transcript = Aldercove.Secrets.seal(Jason.encode!(["A", "B"]), "scan-lines")
    doc = %Document{transcript: transcript}
    assert Document.lines(doc) == ["A", "B"]
    assert Enum.all?(Document.items(doc), &(&1["source"] == %{}))
  end
end
