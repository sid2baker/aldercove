defmodule Aldercove.CleanupTest do
  use ExUnit.Case
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  alias Aldercove.{Account, Cleanup, Identity, Medication, Repo, Role, Scanning}
  alias Aldercove.Scanning.Document
  alias Aldercove.Medication.Plan
  @endpoint Aldercove.Web.Endpoint

  setup do
    for table <- ~w(medication_plans scan_documents sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    {:ok, code} = Identity.setup()
    {:ok, _} = Identity.redeem(code, "owner@example.org", "a temporary password")
    {:ok, token} = Identity.sign_in("owner@example.org", "a temporary password")
    {:ok, id} = Scanning.receive_file("example.png", "example", token)

    {:ok, plan} =
      Medication.open_files([File.read!(Path.join(__DIR__, "fixtures/table.png"))], actor: token)

    %{
      token: token,
      id: id,
      plan: plan,
      conn: init_test_session(build_conn(), %{"token" => token})
    }
  end

  test "date preview freezes the selection and leaves the cutoff day intact", %{
    token: token,
    id: id,
    plan: plan
  } do
    Repo.query!("UPDATE scan_documents SET received_at='2020-01-01T00:00:00.000000Z'")
    assert {:ok, []} = Cleanup.preview(Document, {:before, "2020-01-01"}, token)
    assert {:ok, [%{id: ^id}] = rows} = Cleanup.preview(Document, {:before, "2020-01-02"}, token)
    assert {:error, _} = Cleanup.preview(Document, {:before, "9999-01-01"}, token)
    {:ok, new} = Scanning.receive_file("new.png", "new", token)
    assert :ok = Cleanup.delete(rows, token)
    assert [%{id: ^new}] = Ash.read!(Document, actor: token)
    assert Ash.get!(Plan, plan.id, actor: token)

    assert [[^id, actor_id]] =
             Repo.query!("SELECT subject_id, actor_id FROM events WHERE operation='scan_deleted'").rows

    assert {:ok, %{id: ^actor_id}} = Identity.current(token)
    assert {:ok, []} = Cleanup.preview(Plan, {:before, "2020-01-02"}, token)
  end

  test "a concurrent change or audit failure rolls back the batch", %{token: token, id: id} do
    {:ok, _} = Scanning.receive_file("second.png", "second", token)
    {:ok, [a, b]} = Cleanup.preview(Document, :all, token)
    {:ok, scan} = Scanning.fetch(id, token, :transcript)
    {:ok, _} = Scanning.save_review(scan, ["edited"], actor: token)
    assert :error = Cleanup.delete(Enum.sort_by([a, b], &(&1.id == id)), token)
    assert length(Ash.read!(Document, actor: token)) == 2
    assert [] == Repo.query!("SELECT id FROM events WHERE operation='scan_deleted'").rows

    Repo.query!(
      "CREATE TRIGGER reject_cleanup BEFORE INSERT ON events BEGIN SELECT RAISE(ABORT, 'audit failed'); END"
    )

    try do
      {:ok, all} = Cleanup.preview(Document, :all, token)
      assert :error = Cleanup.delete(all, token)
      assert length(Ash.read!(Document, actor: token)) == 2
    after
      Repo.query!("DROP TRIGGER reject_cleanup")
    end
  end

  test "medication cleanup permission cannot delete scans", %{token: token, id: id, plan: plan} do
    email = "helper@example.org"

    {:ok, code} =
      Account
      |> Ash.ActionInput.for_action(:invite_member, %{email: email}, actor: token)
      |> Ash.run_action()

    {:ok, member} = Identity.redeem(code, email, "a temporary password")

    {:ok, role} =
      Role
      |> Ash.ActionInput.for_action(
        :define_role,
        %{name: "Records", permissions: ~w(scans.view medication.review medication.delete)},
        actor: token
      )
      |> Ash.run_action()

    {:ok, _} =
      Account
      |> Ash.ActionInput.for_action(:assign_roles, %{id: member, kind: :member, role_ids: [role]},
        actor: token
      )
      |> Ash.run_action()

    {:ok, session} = Identity.sign_in(email, "a temporary password")
    assert {:error, _} = Cleanup.preview(Document, [id], session)

    assert {:error, _} =
             Ash.destroy(Ash.get!(Document, id, actor: session), action: :delete, actor: session)

    assert {:ok, view, _} =
             build_conn()
             |> init_test_session(%{"token" => session})
             |> live("/workspace/settings/data")

    render_async(view, 5000)
    refute has_element?(view, "#scans")
    assert has_element?(view, "#cases")
    {:ok, rows} = Cleanup.preview(Plan, [plan.id], session)
    assert :ok = Cleanup.delete(rows, session)
    assert Ash.get!(Document, id, actor: token)
    assert [[1]] = Repo.query!("SELECT count(*) FROM events WHERE operation='case_deleted'").rows
  end

  test "inbox and recent cases require confirmation and can be cancelled", %{
    conn: conn,
    token: token,
    id: id,
    plan: plan
  } do
    {:ok, view, _} = live(conn, "/workspace/medication")
    view |> element("#med-inbox .remove-record") |> render_click()
    assert has_element?(view, "#cleanup-scans [role=alertdialog]", "example.png")
    view |> element("#cleanup-scans button[phx-click=cancel]") |> render_click()
    assert Ash.get!(Document, id, actor: token)
    view |> element("button[phx-value-id='#{plan.id}']") |> render_click()
    view |> element("#cleanup-cases .danger") |> render_click()
    assert [] = Ash.read!(Plan, actor: token)
    assert Ash.get!(Document, id, actor: token)
  end
end
