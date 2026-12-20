# Run record

The run record is the [work record](../../../task.md#results-and-attempts)
of an unattended run. It lets a person trust the result after the run.
Read it, not memory, before each decision.

## Format

Keep one record per Task. Add one row for each decision point: a choice,
a completed step with its check result, a change of approach, a revert,
a stop, or a fixed check. For a repeated loop, add one row per step.

| Field | Content |
| --- | --- |
| Time | The time, in ISO 8601 format. |
| Phase | The phase or part of the work. |
| Decision | What was chosen or done, in one line. |
| Reason | Why, in plain words. |
| Evidence | A pointer that proves it: a change ID, `file:line`, a result file, or a screenshot. Not a paragraph. |
| Result | The state of the stop condition after the step, such as "12 of 40 done", "reverted", or "unknown". |

Write each row in plain words, the way you would tell a colleague. Keep
each cell on one line.

## Rules

- Add rows only. To correct a row, add a new row that replaces it. Do not
  change or delete a row.
- Write a result to the record at once, before the next step. Read the
  row back to confirm it.
- Show a result to a person only after it is in the record.
- When a new run uses an existing record, add a first row that starts the
  run. It names the earlier rows that this run did not write.
- For a wait, record what you wait for, where the result will arrive,
  what to do when it arrives, and the time limit.
- Keep the record out of the delivered result unless a reviewer needs it
  to trust the work, or the Work Contract names its location.

## Resume

When a run starts again, read the record first. Check the time limit.
Collect results that arrived. Skip the work that the record shows as
done. Continue at the first step that is not done.

## Audit

Before you deliver, compare the record with what actually happened: the
changes, the command results, and the files produced.

- Each row matches a real decision or action.
- Each pointer resolves and shows what the row claims.
- Each change of approach, revert, or abandoned approach has a row.

Correct the record with new rows. When a separate reviewer is available
and authorized, ask it to read the record and look for weak evidence,
skipped checks, and risky choices. State in the report whether a separate
reviewer read it.
