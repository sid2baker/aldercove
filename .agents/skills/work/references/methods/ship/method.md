---
name: ship
description: "Use when the Task needs a checked Git change in the exact delivery state the user requests, such as a commit, push, pull request, merge, tag, or release. Returns direct evidence of that state."
---

# Ship

## Check

1. Identify the exact change, repository, branch, target, and action.
   Inspect current local state and any remote state the action depends on.
   Preserve unrelated changes.
2. Check that the evidence applies to the change you will deliver. Treat
   stale evidence as a failed check and return it to the assignee before
   you continue.
3. Before a merge, get the current remote state again. Do not merge a
   branch that is behind its base, or a branch whose base changed its
   files after the last passing checks. Return such a branch for an
   update, or raise a stop when the update needs authority.
4. For an old change, propose before a rebase whether to update it,
   rework it, or close it. Bring a rework or a close to the person with
   authority. A rebase without conflicts does not prove that the
   change is still correct. Compare the old and new versions of the
   change.
5. When you take over work from another assignee, treat their handoff as
   context, not as evidence. Keep the credit of the original authors.

## Deliver

1. Carry out the authorized action. Treat commit, push, pull request,
   monitoring, merge, tag, and release as distinct actions. History changes,
   forced updates, deletions, and bypasses require authority for the
   specific action. Do not weaken a check to get a pass. Use the
   [false pass list](../verify/references/evidence.md#false-passes).
   Make the change easy to review:
   - Order commits by dependency, such as data, core, connections,
     interface, and tests. Do not hide a change in behavior in a cleanup
     commit.
   - Record the tree ID before a history change and compare it after.
   - Start a pull request description with the problem and the reason.
     Separate mechanical files from files with logic. If a description
     cannot make the change easy to review, recommend a split.
2. Check the resulting state with direct evidence such as a commit ID,
   remote ref, pull request state, or release record. Follow through to
   the requested condition when the assignment includes monitoring.
   For an uncertain result, use the
   [interrupted delivery rule](../../phases/deliver.md#interrupted-delivery).
3. For a release in stages, use the [rollout guide](references/rollout.md).
4. Return the delivery evidence. Hand approved cleanup to
   [Closeout](../closeout/method.md) when the goal includes it.

Delivery is complete when direct evidence shows the exact requested
state. For a [stop](../../loop.md#stop-and-call), report the remaining
action and its unmet condition.
