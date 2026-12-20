---
name: lead
description: "Use when the Task needs authorized delegation of ready Tasks and integration of their results. Returns the integrated result, checked against the full assignment."
---

# Lead

Start ready Tasks according to the plan.

1. Inspect the [Task graph](../../task.md#task-graph). Select ready Tasks.
   Check that each assignee has the
   [ability](../../role.md#how-to-process-evidence) and resources the Task
   needs.
2. Use the [delegation handoff](references/handoff.md) to give each assignee
   its [Work Contract](../../task.md#task-fields). Check that the authority
   covers the tool, the data you send, and the worker's actions. Use a native
   subagent for work in the same host. Use an authorized tool for work in
   another host. If neither route can meet the terms, return the ready brief
   and the unmet condition.
3. Track each attempt, return, and stop. Check the [attempt state after an
   interruption](references/handoff.md#check-an-interrupted-attempt) before
   you retry. Pass each stop that you cannot
   resolve to the person who can resolve it at once, with its condition
   unchanged. Start dependent Tasks when their inputs and [dependency
   conditions](../../task.md#task-graph) are met and they have authority
   to start. When a child Task must stop before its result is ready,
   have its assignee use [Pause and Resume](../pause-resume/method.md).
   Raise a stop for a stalled Task: two progress reviews with no
   progress, or cost outside its limit. For long
   work, keep a decision record of each fork, change of direction, and
   revert, with its reason and evidence. Add corrections as new entries.
   The proposed [run record](../drive/references/run-record.md) format fits.
4. Check each child result against its Work Contract. Check the actual
   result, not the assignee's report of it. Return a failed check to the
   assignee. Apply the [repeated failure rule](../../loop.md#repeated-failure)
   to the returns. Use an available checked
   result when the dependency requires only Check. If the dependency
   requires delivery or acceptance, wait for that condition and record
   its evidence. The parent assignee integrates the results and checks
   the combined result against the full assignment.
5. Deliver the result and name the person responsible for each remaining
   obligation.

For [competing attempts](../../task.md#results-and-attempts), give each
assignee the same brief and work in isolation. Give each assignee the
acceptance criteria and hard constraints. Keep only the comparison weights
from the assignees. This is a proposed default. Score each candidate against
each criterion. A candidate that fails a hard constraint cannot win on other
criteria. When the candidates differ widely, the brief was not clear. Revise
the brief and do not average the results. Agreement among candidates is not
proof.

The integrated result is ready to deliver when it passes its checks.
For a [stopped](../../loop.md#stop-and-call) Task, report the missing
condition and the person who can resolve it.
