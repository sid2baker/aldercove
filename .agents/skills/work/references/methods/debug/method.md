---
name: debug
description: "Use when a software or agent failure needs a supported diagnosis or an authorized repair. Returns a causal account or a checked repair with evidence from the original failure case."
---

# Debug

## Scope and Do

1. Identify the failing environment, version, inputs, and relevant
   changes. State the observed and expected behavior. Check the requirement
   before you identify the difference as a defect. Keep the target read-only for
   diagnosis. Use the Work Contract for any changes or checks with side effects.
   Check the environment first: branch, dependency state, runtime version,
   configuration, stale builds, and local changes. Treat uncommitted
   changes as a possible cause.
2. Build a **feedback loop** before you form a hypothesis: one check that
   fails on this exact symptom, gives the same result each time, runs fast,
   and runs without a person when possible. Prefer an existing test. Use the
   [feedback loop guide](references/feedback-loop.md) to build or improve
   one. If you cannot build a loop, raise a
   [stop](../../loop.md#stop-and-call) and ask for the access, artifact, or
   instrumentation you need. For an intermittent fault, test pollution, a
   race, performance, or a changed score, use the [special
   cases](references/cases.md).
3. Reduce the failing case one input or condition at a time. Trace from
   the symptom to the first invalid state or operation. Read a stack trace
   from the deepest frame up. Record what enters and leaves each boundary
   to find the layer that fails. For a regression, bisect between a known
   good and a known bad state with the feedback loop as the test. Check
   nearby working paths and relevant changes.
4. List the beliefs that must be true for the current explanation. Mark
   each one verified or assumed. Rank three to five plausible causes. For
   each, state a prediction that evidence can disprove: "If X is the
   cause, changing Y removes the failure." The prediction names an
   observation that you have not made yet. Change one thing per probe.
   Show the ranking to the requester when their knowledge can change it.
5. Confirm the chain from trigger to first fault through propagation to
   symptom. State the evidence and limits for each material link. Ask
   whether the state that starts the failure is valid. If it is valid, fix
   the code where it fails. If it is not valid, fix the source of that
   state. A guard at the symptom hides the cause.

For a failed agent run, use the [agent run guide](references/agent-run.md).
Redact private inputs. A recovered run supplies evidence for that run. Use
a repeatable case to check a durable repair.

### Stop and step back

Apply the [repeated failure rule](../../loop.md#repeated-failure). Three
rejected hypotheses count as three failed attempts. Before the stop,
return to the beliefs in step 4 and to the requirement.

- Treat these as signs of guessing: "I will just try", "a quick fix for
  now", "it is probably X", and several changes in one probe.

| Pattern | Likely problem |
| --- | --- |
| Hypotheses point to different subsystems. | The design or the boundary between parts. |
| Evidence contradicts itself. | A wrong model of how the system works. |
| The case passes locally and fails in another environment. | Environment, configuration, or data. |
| The fix works, but its prediction was wrong. | A fix of the symptom, not the cause. |

Use the table to state the likely problem in the stop.

### Repair

For an authorized repair, keep a failing case before the change when
possible. Put the regression check at a seam that reproduces the real
failure pattern. If no seam can do this, report that as a finding. Fix
the confirmed cause at its source. Mark temporary instrumentation with
one unique tag so that one search finds all of it. Remove it before you
check the final candidate. Do not weaken a check to get a pass. Use the
[false pass list](../verify/references/evidence.md#false-passes).

## Check and Deliver

Check the reproduction and the evidence for each link in the causal
chain. Return the diagnosis and its limits. When the cause is still
uncertain, return the supported findings and the evidence needed next.
When diagnosis and repair are separate Tasks, give the checked diagnosis
to the repair assignee before repair starts.

For a repair, run the original check, the focused regression check, and
any checks for affected users or callers. If the original failure still
occurs, use the new evidence to reassess the cause before another change.
Give the recipient the before and after evidence and any gap in verification.

Use this report form. State evidence, not expectation. Do not write that
a change "should fix" the failure.

```text
Symptom:      observed and expected behavior, environment
Reproduction: the feedback loop and its result
Cause:        chain from trigger to symptom, with file:line for each link
Repair:       change and location, or "diagnosis only"
Evidence:     before and after results of the original check
Regression:   the check that protects the repair and what it does not catch
Prevention:   one cheap signal, such as a log field, metric, or assertion,
              that would have shown the cause sooner
Confidence:   supported, partial, or unknown, with the open gaps
```
