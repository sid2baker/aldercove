# Plan checks

**Status** — Proposed defaults until the owner accepts them.

## Impact

Check each area in this order: code, data, interfaces, tests,
documentation, and release and rollback. For each area, state what
changes, who uses it, and how you will check it.

## Design warning signs

Check the selected design for these signs:

- A module whose interface is almost as complex as its code.
- Details of one module that other modules must know.
- Parts divided by the order of execution instead of by knowledge.
- A method that only passes a call to another method.
- One responsibility that several owners share.
- Two ways to do the same task.
- Internal parts that callers can import.
- A list that people must keep the same as another list by hand.

## Failure modes

Use [Risk Review](../../risk-review/method.md) for risks outside the
design, such as people, cost, and dependencies.

For each new path, record one realistic failure in production, the check
that catches it, how the code handles it, and whether the user sees it.
A failure with no check, no handling, and no visible signal is a critical
gap. Trace the normal path, empty and missing input, and an error from an
upstream part. Give each performance risk a scale, or mark it unknown.

## Task size

Divide a Task when it changes eight or more files, has more than three
acceptance criteria, changes two separate subsystems, or needs "and" in
its result. Put a checkpoint after every two or three Tasks. For a wide
interface change, add the new interface, move the callers, and then
remove the old interface.

## Time check

Ask what the implementer needs first, which questions come up during the
work, and what can go wrong at integration. Add the answers to the plan.
