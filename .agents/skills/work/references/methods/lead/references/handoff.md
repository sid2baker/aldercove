# Delegation handoff

Use one handoff for a native subagent or for an agent in a different tool.
The Work Contract defines the assignment. The tool starts the attempt and
returns its result.

## Before launch

1. Send a brief with the child and parent Task IDs, the required result,
   coverage, acceptance criteria, and required evidence. Include the exact
   input revision or artifact, relevant interfaces, and decisions already
   made. Include only the context the Task needs. Give a verifier the
   criteria and candidate without suggesting a finding.
2. State the assigner, assignee, recipient, and acceptor. Include the target
   completion, available resources, time and cost limits, permitted actions
   and targets, reserved decisions, and stop conditions. Keep the child
   within the parent grant. Confirm that the host and worker can enforce
   the limits, including what data can go to the worker. Use separate write
   scopes for parallel edits. If a checkout is shared, allow only one writer
   at a time.
3. Have the worker confirm the terms and check its access before it starts
   the assigned work. For a single non-interactive call, make this the
   worker's first step. Require it to return a stop if it cannot proceed
   within the terms. If a decision must come from the assigner before work
   starts, resolve it before launch.
4. Link the attempt to its Task in the
   [work record](../../../task.md#results-and-attempts). Record the tool and
   attempt ID. Add the run or session ID when the tool supplies it.

## Collect the return

Ask for the Task ID and one of these returns:

- A checked result with the candidate or its location and evidence for each
  required check.
- A checked result with the same evidence and any material concerns.
- A stop with the exact unmet condition, what the worker tried, and any
  partial result or possible side effect.

Record the location of the candidate and evidence when it arrives. Use
structured output when the receiving tool supports it. Match the return
to the Task and its assigned input. Inspect the evidence before you mark
the result checked.

## Check an interrupted attempt

If a run times out or returns an incomplete response, check its run state,
output location, and any target it could have changed. If it is still active,
track or stop it within the grant before you consider a replacement. If you
find a complete return, check it. If the outcome of a possible side effect
remains unknown, record a stop and hold the affected Tasks. Retry only when
you can stay within the limits and avoid duplicate work or effects. Apply the
[recovery rules](../../../loop.md#recover-and-continue).

If the attempt ended without a complete return, keep the required check
open. Hold Tasks that need its checked result, even when the target is
unchanged.

## Proposed examples

| Assignment | Tool route |
| --- | --- |
| Two agents in the same host can research independent questions. | Give each native subagent one question. Check its evidence before combining the results. |
| An agent in another tool can verify a fixed revision. | Give the agent read-only access to the revision and ask for evidence for each criterion. Check the evidence against that revision. |
