---
name: routine
description: "Use when the Task lists, shows, defines, revises, validates, or runs local routines. Returns the requested inspection, a checked definition, or the result and evidence for each routine in the run."
---

# Routine

## Scope and Plan

Use the active project's documented routine location and format. When
the project has no other convention, use `docs/routines/` and the
[routine format](references/format.md). Check that the resolved routine
directory is inside the project and each file is inside that directory.
Report multiple matches when an ambiguous name prevents selection. Apply
each routine's maximum effect (its `authority` field) to all its actions.

- **List or show.** Report available routines, their status, or the named
  definition and its references.
- **Define or revise.** Make the requested local change. Preserve stable
  IDs and valid references. Update the routine index if the project uses one.
- **Validate.** Check the file format and dependency graph. Return findings
  without running the routines.
- **Run.** Run only the requested routine or set. Resolve required
  inclusions before execution. For `all`, select active routines. Require
  their direct and indirect prerequisites to be active. Hold affected
  routines as a [stop](../../loop.md#stop-and-call) and name each paused
  prerequisite.

## Do

For a run, check filenames, IDs, inputs, limits, and authority. Resolve
duplicate IDs, missing references, invalid effects, and cycles before
starting affected routines. Order dependencies and run each routine at
most once, including a routine selected through more than one path.

Use each routine's result and limits as input to a Task. An event or
schedule in a definition describes a trigger. Creating a schedule needs
its own assignment.

If a prerequisite fails, hold its dependents as a stop. Continue
independent routines only when their inputs and shared state remain valid.

## Check and Deliver

Check a changed definition against the format and its dependent routines.
For a run, check each result against the routine's acceptance criteria.
Record findings, blocked decisions, and the next owner. Give the recipient
the overall result and its evidence. Keep run results outside the definition.
