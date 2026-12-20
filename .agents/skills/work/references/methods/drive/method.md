---
name: drive
description: "Use when one Task must continue with no person present until a checkable stop condition passes or a real blocker remains. Returns the result checked against the stop condition, or a resume note, with a run record and the items that need a person."
---

# Drive

**Status** — Proposed Method until the owner accepts it.

Drive carries one Task to its stop condition while no person watches.
Use it together with the Method for the result, such as
[Production](../production/method.md), [Optimize](../optimize/method.md),
or [Ship](../ship/method.md). Drive adds the rules for work without a
person. When the Method for the result sets its own stop condition, such
as Optimize, the run ends only when both conditions are met. Use
[Routine](../routine/method.md) for work that repeats on a
schedule, and [Pause and Resume](../pause-resume/method.md) when the
person asks only to stop.

## Scope

The person is present at the start, and not after. Settle each decision
that you can see in advance before the run starts.

1. Write the **stop condition** as a check that gives yes or no, such as
   "all required tests pass" or "each of the 40 records has an owner".
   "Make it good" is not a stop condition. Make the check also report
   progress, such as the number of passing tests or completed records.
2. Write the **boundaries**: what the run must not do to meet the condition.
   Include the [false passes](../verify/references/evidence.md#false-passes)
   that apply.
3. Record the authority, the limits, and the decisions that the assignee
   can make. Record the reserved decisions and who holds each one.
4. Choose the rigor by the cost of a mistake. Work that cannot be
   reversed, or that affects many people, gets more checks and gates.
   Reversible work with a small effect gets fewer.
5. Run the [launch check](references/launch-check.md). If it fails, do
   not start. Correct the terms with the person.

Include the stop condition and boundaries in the [startup
line](../../../SKILL.md#show-the-startup-line). If the launch check changes
the terms, update the line before the run starts.

## Do

1. Make a [run record](references/run-record.md) before the first change.
   Record the starting state with the same check that the stop condition
   uses.
2. Work in small steps. In each step, make the smallest change that the
   evidence supports, run the check, and keep the change only when the
   progress count improves and nothing that passed before now fails. A side
   fix from step 6 counts when it removes a blocker. Otherwise, revert it.
   Add one row to the run record for each step.
3. Check the actual result, not a report of it. When a check passes too
   easily, suspect the check before you trust the result.
4. Make each choice that the grant gives you. Do not wait for an answer
   that no person can give. Record each choice and its reason, so that
   the person can review it later.
5. Raise a [stop](../../loop.md#stop-and-call) for a reserved decision,
   an action outside the grant, missing authority, or an irreversible
   action that the grant does not name. Do not apply a default to a
   reserved decision. Hold only the affected work and continue
   independent work.
6. Fix problems that block the stop condition when they are inside the
   scope, such as a broken check or a related defect. Record other
   problems in a "seen, not changed" list. After each side fix, return to
   the stop condition.
7. When progress stops, change the type of approach. Combine near misses,
   read the source again, or try a more different idea. After two changes of
   approach in a row with no progress, raise a stop. This is a proposed
   default. Apply the [repeated failure
   rule](../../loop.md#repeated-failure) to failed checks. Do not change the
   stop condition or the boundaries to finish.
8. Keep the run inside its limits. Report a risk to the target completion
   in the run record when you see it. Stop at a limit.
9. To wait for a result, use the host's wait, monitor, or event mechanism.
   Prefer an event. When there is none, check at an interval that fits how
   fast the result changes. A new scheduled or repeating action needs its
   own grant by the [default limits](../../task.md#limits). If the host
   cannot continue the run, do as much as the run permits, and then use
   Pause and Resume.

When you delegate a step, give each delegate the full brief, its stop
condition, and its own place to write. Use [Lead](../lead/method.md).
Check the delegate's actual result.

## Check

When the stop condition passes, check the whole result in its target context
with the original check. Then [audit the run
record](references/run-record.md#audit). The stop condition is not an
acceptance. The named acceptor decides.

## Deliver

Give the person:

- the stop condition and its final state, with evidence;
- the steps run, the changes kept and reverted, and what landed;
- each choice that you made for the person to review;
- each stop held, its unmet condition, and who can resolve it;
- the "seen, not changed" list and the run record location;
- an **Attention** list: weak evidence, skipped checks, and choices that
  look risky now. "None" is a valid entry.

If the run ended before the stop condition passed, also give the resume
note from Pause and Resume. Keep the Task open.
