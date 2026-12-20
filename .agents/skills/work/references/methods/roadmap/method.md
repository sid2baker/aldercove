---
name: roadmap
description: "Use when the destination is clear and dependent decisions need several reviews to resolve. Returns a checked roadmap, a decision update, or a status report for the owner."
---

# Roadmap

Use [Idea](../idea/method.md) for an unsettled destination and
[Shape](../shape/method.md) when one planning session is enough.

## Scope and Plan

Give the roadmap a stable ID, destination, acceptance evidence, accountable
owner, time horizon, review point, and authority limits. Use the
established project record and storage format. If none exists, use
Markdown at the authorized location. Preserve existing IDs and storage
rules.

Give each decision a stable ID, one answerable question, prerequisite IDs,
owner, review point, status, and expected evidence. Record the resolution,
its source, and a trigger to review it, with a threshold and an owner. Keep
broad unknown areas visible until they can be stated as questions. Record
excluded decisions and their reasons.

## Do

- **Create.** Record the destination, known decisions, and major unknowns.
  List the open decisions that have no unresolved prerequisite.
- **Advance.** Select the named decision or the highest-value open decision
  whose prerequisites are met. If a named decision already has an answer,
  return it. If it is blocked, report the missing prerequisite. Gather
  evidence or ask the person who can decide. Use
  [Research](../research/method.md), a [Prototype](../prototype/method.md),
  or prerequisite work when it answers the question. Record one resolution
  unless the assignment asks for more. Update dependent decisions and name
  the next review point.
- **Status.** Report resolved, ready, and blocked decisions. List areas
  where a question still needs to be defined.

## Check and Deliver

Check the graph before a write and read the saved result back. Verify
that IDs are unique, prerequisite IDs exist, and there are no cycles.
For a file that supports one writer, hold the update when another writer
is active or the version changed. Report the conflict to the owner.
A resolved decision needs a recorded choice from its owner. Evidence and
a recommendation, such as a [Research](../research/method.md) result,
support the choice. They do not make it, unless the Work Contract gives
that decision to the assignee.

Give the owner the result, remaining decisions, and next review point.
When all required decisions and material unknowns are resolved, give the
next planner the destination, decisions, and evidence. Implementation Tasks
need their own assignments.
