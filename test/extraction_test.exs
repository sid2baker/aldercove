defmodule Aldercove.ExtractionTest do
  use ExUnit.Case
  alias Aldercove.{Identity, Medication, Repo}
  alias Medication.{Plan, ExtractionAgent, LocalModel}
  @image File.read!(Path.join(__DIR__, "fixtures/table.png"))
  @selection %{"view" => Aldercove.Scanning.Adjustment.default(), "crop" => [0, 0, 1, 1]}

  setup do
    for table <- ~w(medication_plans sessions accounts roles events branding),
        do: Repo.query!("DELETE FROM " <> table)

    {:ok, code} = Identity.setup()
    {:ok, _} = Identity.redeem(code, "review@example.org", "a temporary password")
    {:ok, token} = Identity.sign_in("review@example.org", "a temporary password")
    {:ok, %{ash: scope}} = AshJido.ActorScope.caller_context(token, nil)
    {:ok, actor} = AshJido.ActorScope.actor(scope)
    {:ok, plan} = Medication.open_files([@image, @image], actor: token)
    %{token: token, actor: actor, plan: plan}
  end

  test "a page checkpoint survives a worker restart and agents cannot confirm", %{
    token: token,
    actor: actor,
    plan: plan
  } do
    assert {:ok, queued} =
             Medication.begin_extraction(plan, [@selection, @selection], "en", actor: token)

    assert {:ok, "next"} = Medication.extract_page(plan.id, queued.version, actor: actor)
    assert {:error, _} = Medication.extract_page(plan.id, queued.version, actor: actor)
    saved = Medication.get_plan!(plan.id, actor: token)
    assert Plan.extraction(saved)["next"] == 2
    assert length(Plan.entries(saved)) == 2
    refute String.contains?(saved.review, "Fresh")
    assert {:ok, pid} = ExtractionAgent.start(saved, token)
    ref = Process.monitor(pid)
    assert_receive {:DOWN, ^ref, :process, ^pid, :normal}, 30000
    done = Medication.get_plan!(plan.id, actor: token)
    assert is_nil(done.extraction)
    assert Enum.map(Plan.entries(done), & &1["source"]["page"]) == [1, 1, 2, 2]
    assert Enum.all?(Plan.entries(done), & &1["question"])
    fields = %{"product" => "Example", "dose" => "as written"}

    assert {:error, _} = Medication.review(done, 0, fields, "confirm", actor: token)

    assert {:error, %Ash.Error.Forbidden{}} = Medication.learn_name("Example", actor: actor)
    assert {:ok, answered} = Medication.review(done, 0, fields, "answer", actor: token)
    refute hd(Plan.entries(answered))["question"]
    refute hd(Plan.entries(answered))["decision"]
    refute Plan.ready?(Plan.entries(answered))

    assert {:error, %Ash.Error.Forbidden{}} =
             Medication.review(answered, 0, fields, "confirm", actor: actor)

    assert {:error, %Ash.Error.Forbidden{}} =
             Medication.review(answered, 0, fields, "exclude", actor: actor)

    assert {:ok, _} = Medication.review(answered, 0, fields, "confirm", actor: token)
  end

  test "pause is durable and a completed operation waits for resume", %{
    plan: plan,
    token: token,
    actor: actor
  } do
    queued = Medication.begin_extraction!(plan, [@selection, @selection], "en", actor: token)

    assert {:error, %Ash.Error.Forbidden{}} =
             Medication.control_extraction(queued, :pause, actor: actor)

    paused = Medication.control_extraction!(queued, :pause, actor: token)

    row = %{
      "source" => %{"page" => 1},
      "text" => "review",
      "question" => "name",
      "cells" => [%{"text" => "review", "box" => [0, 0, 1, 1]}]
    }

    saved = Medication.checkpoint!(paused, [row], actor: actor)
    assert %{"status" => "paused", "draft" => [^row]} = Plan.extraction(saved)
    assert {:error, _} = Medication.extract_page(saved.id, saved.version, actor: actor)
    resumed = Medication.control_extraction!(saved, :resume, actor: token)
    assert {:ok, "next"} = Medication.extract_page(plan.id, resumed.version, actor: actor)
    current = Medication.get_plan!(plan.id, actor: token)
    assert Plan.extraction(current)["next"] == 2
    assert [^row] = Plan.items(current)
  end

  test "stop invalidates in-flight work, manual corrections survive the next page", %{
    plan: plan,
    token: token,
    actor: actor
  } do
    queued = Medication.begin_extraction!(plan, [@selection, @selection], "en", actor: token)
    row = %{"source" => %{"page" => 1}, "text" => "corrected"}
    stopped = Medication.control_extraction!(queued, :stop, actor: token)
    assert {:error, _} = Medication.checkpoint(queued, [row], actor: actor)
    assert {:error, _} = Medication.checkpoint(stopped, [row], actor: actor)

    assert {:error, _} =
             Medication.finish_page(stopped, [Map.put(row, "decision", "confirm")], actor: token)

    manual = Medication.finish_page!(stopped, [row], actor: token)
    assert Plan.extraction(manual)["next"] == 2
    assert {:ok, "done"} = Medication.extract_page(plan.id, manual.version, actor: actor)
    assert [^row, _, _] = Medication.get_plan!(plan.id, actor: token) |> Plan.items()
  end

  test "an agent can run all pages without a LiveView", %{token: token, plan: plan} do
    queued = Medication.begin_extraction!(plan, [@selection, @selection], "en", actor: token)
    id = plan.id
    :ok = Phoenix.PubSub.subscribe(Aldercove.PubSub, ExtractionAgent.topic(id))
    {:ok, pid} = ExtractionAgent.start(queued, token)
    ref = Process.monitor(pid)
    assert_receive {:DOWN, ^ref, :process, ^pid, :normal}, 30000
    done = Medication.get_plan!(plan.id, actor: token)
    assert is_nil(done.extraction)
    assert length(Plan.entries(done)) == 4

    assert_received {:extraction, ^id,
                     {:stage, _, %{stage: :reading, box: [_, _, _, _], index: 1}}}

    assert_received {:extraction, ^id, {:stage, _, %{stage: :searching}}}
    assert_received {:extraction, ^id, :ended}
    assert Aldercove.Medication.Progress.latest(done) == %{}
  end

  test "lost access stops work and stale or forged decisions cannot enter a checkpoint", %{
    token: token,
    actor: actor,
    plan: plan
  } do
    queued = Medication.begin_extraction!(plan, [@selection, @selection], "en", actor: token)
    forged = %{"source" => %{"page" => 1}, "text" => "x", "decision" => "confirm"}
    assert {:error, _} = Medication.checkpoint(queued, [forged], actor: actor)

    assert {:error, _} =
             Medication.checkpoint(queued, [Map.delete(forged, "decision")], actor: token)

    assert :ok = Identity.sign_out(token)
    assert {:error, _} = Medication.extract_page(plan.id, queued.version, actor: actor)

    assert {:error, _} =
             Medication.checkpoint(queued, [Map.delete(forged, "decision")], actor: actor)
  end

  test "model proposals are scoped to literal spans, never doses or decisions" do
    row = %{"text" => "Example 600 mg", "fields" => %{"dose" => "unchanged"}}

    [result] =
      LocalModel.apply_suggestions([row], %{
        "0" => %{
          "product" => "Example",
          "strength" => "00 mg",
          "dose" => "600 mg",
          "decision" => "confirm"
        }
      })

    assert result["fields"] == %{"product" => "Example", "dose" => "unchanged"}
    assert result["model_fields"] == ["product"]
  end
end
