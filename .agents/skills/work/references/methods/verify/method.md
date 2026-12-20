---
name: verify
description: "Use when the Task needs a check of a candidate, including an integrated result, or a source review with findings. Returns a verdict with evidence or a named gap for each required criterion."
---

# Verify

1. Identify the exact candidate and its acceptance criteria. Keep the
   candidate read-only. Use isolated temporary checks when authorized.
   State each claim as a condition, a measure, and a threshold.
2. Look for what is wrong. Treat the assignee's report as claims to check.
   Make your own check before you read the assignee's reasoning or the
   output of automated reviewers. When you brief a separate verifier, give
   it the candidate, criteria, and evidence, not your conclusion.
3. Match each criterion to direct evidence. Use the
   [evidence guide](references/evidence.md) to select the evidence for the
   type of result and to state how strong it is. For a change in behavior,
   compare a baseline with the candidate under the same conditions. For a
   source review, such as a security review, use the
   [review guide](references/review.md). To find defects in a running
   application without fixed criteria, use the
   [exploratory check](references/explore.md). Mark gaps where deployment,
   configuration, or owner evidence is unavailable.
4. Apply the [verifier rule](../../loop.md#recover-and-continue). When the
   Work Contract requires a separate verifier and none is available, record
   the check as blocked, keep it open, and raise a
   [stop](../../loop.md#stop-and-call). When you are the assignee, label
   each verdict that you give as self-checked. When you are the separate
   verifier, label it with your role. State evidence limits.
   Record pass when the evidence meets the criterion, fail when it shows
   a defect, unknown when it is inconclusive, or blocked when a required
   check cannot run. A missing baseline or an uncontrolled difference
   makes the verdict unknown. Do not soften a fail.
5. Return failures to the assignee. The assignee uses
   [Review Response](../review-response/method.md) to act on findings.
   Apply the same criteria to the revised candidate. Use at most three
   review rounds, or five for security or data loss. These are proposed
   defaults. The last round is not an acceptance. If failures remain,
   raise a stop. Report the verdict to the assigner. The assignee
   delivers the result.

Identify the exact candidate in the verdict. Give evidence or name the gap
for each required criterion. For a review, use the
[review criteria](../../phases/check.md#reviews) to decide whether the
review is ready to deliver.
