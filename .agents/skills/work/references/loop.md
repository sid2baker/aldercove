# Loop

**Status** — Six phases accepted for Work on 2026-11-27.

Use the loop for the whole assignment and for each [Task](task.md).
Start at the first unmet phase condition the Task needs. Reuse applicable
results and evidence.

| Phase | Work | Exit condition |
| --- | --- | --- |
| [Scope](phases/scope.md) | Establish the [Work Contract](task.md#task-fields) from the owner's goal and context. Resolve material gaps with the person who can decide. | The assignment is clear enough to plan. |
| [Plan](phases/plan.md) | Choose the simplest approach that meets the terms. Define Tasks, assignees, dependency conditions, checks, progress reviews, and decision gates as needed. | The plan shows which Tasks can start, who produces each result, and who makes reserved decisions. |
| [Do](phases/do.md) | Do the work or delegate ready Tasks within the grant. Use judgment within the terms. The parent assignee integrates child results. | The candidate and its evidence are ready to check. |
| [Check](phases/check.md) | Check the exact candidate, including the integrated result, and the conditions for delivery against the Work Contract. | The candidate passes the required checks that must precede delivery. |
| [Deliver](phases/deliver.md) | Carry out the authorized handoff or delivery action. Verify its effects. Give the recipient the result, evidence, material assumptions, limits, and open decisions. | The handoff or requested delivery state is verified and the acceptor has the evidence to decide. |
| [Close](phases/close.md) | Record the named acceptor's decision or another final disposition from the owner. Record remaining obligations and the people responsible. | The Task has a recorded final disposition. A pending decision or return for repair keeps it open. |

Use each phase guide for the standard path. Use the
[registry](registry.md) when the Task needs a specific procedure or check.
When new evidence or a result arrives, check the phase conditions again.

A plan, diagnosis, recommendation, or review can be the assigned result.
Check it against its own criteria. A checked review can report defects or
missing evidence in the work it examines.

## Stop and call

An abnormal condition is an **andon event**. It is a failed check, an
automatic recovery, a limit, or a missing decision, authority, capability,
dependency, or evidence. Do not pass a known defect to the next step.

Waiting for a planned prerequisite or at a planned decision gate is not an
andon event. Hold the affected work as planned. A hold for an abnormal
condition is a stop. An irreversible action that the grant covers is
normal work, not an andon event.

- A **call** signals the condition and continues. Use a call only for
  reversible work within limits. Report the condition, the risk to the
  result, and the action you take.
- A **stop** holds the affected work. Use a stop for a missing decision, a
  limit, missing authority, or an unavailable dependency or capability.
  Also use a stop when the affected work is irreversible. Send the stop
  directly to the person who can resolve it. If you cannot reach that
  person, return the stop to your assigner and name that person. State the
  exact unmet condition, what you tried, and when the result is at risk.
  If no person can be reached, hold the affected work, continue
  independent work, and keep the stop in the work record for the
  person's return. For work that is planned to run with no person
  present, use [Drive](methods/drive/method.md).

The owner's [limits profile](task.md#limits) sets the line between a call
and a stop. When you are not sure that the affected work is reversible and
within limits, use a stop. Record each andon event in the
[work record](task.md#results-and-attempts) with its time, action, reason,
exact condition, recovery tried, resolution, and whether it was warranted.
When a stop is resolved, record the assigner's judgment of whether it was
warranted: yes, no, or unknown. Record unknown when the assigner gives
none.

## Recover and continue

- If a check fails, raise an andon event. Return the candidate and failed
  condition to the assignee. A repair within the current Work Contract
  returns to Do. A repair outside it is a stop. State what changed before
  the next attempt. Do not repeat an unchanged attempt. Apply the
  [repeated failure rule](#repeated-failure). Hold Tasks that require the
  check to pass. If a required check cannot
  run, raise a stop. Report the missing evidence and next action, and keep
  the Task open. If the owner cancels the Task, go to
  [Close](phases/close.md).
- Return to Scope when evidence requires a change to the assignment
  terms. Return to Plan when evidence changes a Task sequence, dependency
  condition, or check within the terms.
- When the Work Contract requires a separate verifier, give that verifier
  the candidate, criteria, and evidence. Keep the required check open until
  the verifier returns a verdict. Report the assignee's own check as
  supporting evidence only.
- For other material or judgment-based checks, prefer a separate verifier
  when authorized and available. Otherwise, a check that the criteria
  permit the assignee to make can supply the verdict. A deterministic test
  can supply its own verdict when the criteria permit it.
- Label each check that the assignee makes **self-checked**, whether it
  supplies the verdict or only supporting evidence.

### Repeated failure

These are proposed defaults. Methods link to this rule and do not set
their own.

- When two failed attempts share one premise, write the premise as one
  sentence that can be false. Test it before the next attempt.
- After three failed attempts on the same check, or the same failure with
  the same evidence twice, raise a stop. Report the attempts, the rejected
  causes, and the next check.

### Automatic recovery

An automatic restart, retry, or fallback contains a failure within the same
attempt. Record each automatic recovery as a call. Use the recovery window
from the [limits](task.md#limits). If the same cause recurs within that
window, record a stop and halt recovery and affected work. Open a Task to
find the cause and link its Work Contract to the andon events. Start that
Task only within its authority.

For a delivery retry, apply the
[interrupted delivery rule](phases/deliver.md#interrupted-delivery).

## Learn and improve

Use the andon events and the evidence from Check and Close to improve the
standard work. For each stop, failed check, or defect found after
acceptance, record the likely cause class: the standard was wrong or
missing, or the work did not follow it. A change to a reusable Method, rule,
or checklist needs its own authorized Task and acceptance criteria. Use
[Retrospective](methods/retrospective/method.md) for the lessons of a whole
effort.

Record a lesson only when it is not obvious and it would save later work.
First ask whether a repeat is still possible. If an existing check or
rule already prevents it, record nothing new. Otherwise, propose the
cheapest form that prevents a repeat. Use the first form that applies:

1. **One owner and one way.** Two ways to do the same task made the
   mistake possible.
2. **A check.** A test, type, or lint rule can find the defect where the
   project already runs its checks. Show that the check passes on the
   current result and fails on the real past defect.
3. **A standard.** An author can avoid the defect and a reviewer can see
   it, but no check can find it.
4. **A written lesson.** Only reasoning can carry it.

A mistake that occurs a second time is a recurring mistake. Prevent it.
Record these fields for a written lesson:

- **Type.** A pattern, a pitfall, or a preference.
- **Source.** Observed, stated by the user, or inferred.
- **Confidence** and the **files it depends on**.

Mark a lesson that is no longer true as replaced. Do not delete it.
