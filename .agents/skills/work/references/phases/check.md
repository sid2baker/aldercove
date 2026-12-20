# Check

Use the acceptance criteria to decide what the evidence must show. Choose
the fewest direct checks that can detect a failure to meet the criteria.
Check the exact candidate or state in normal use and in exceptions that
could change the verdict. Use the
[evidence guide](../methods/verify/references/evidence.md) to select
evidence for the type of result. If you claim that behavior changed,
compare the baseline and candidate under the same conditions.

Record what you checked, the conditions, and what you observed. State
which conclusions depend on inference. Identify claims that still need
evidence.

Keep all required checks for security, data protection, accessibility,
safety, and recovery.
Check the conditions that must hold before delivery. Verify effects
that the delivery action creates in [Deliver](deliver.md).

Use any result-specific checks from the selected Method. When the Task
needs a separate verdict or the [registry](../registry.md) selects Verify
for a source review, use [Verify](../methods/verify/method.md). Apply the
[recovery and verifier rules](../loop.md#recover-and-continue). A failed
check is an [andon event](../loop.md#stop-and-call).

## Reviews

Check the review against its own acceptance criteria. Deliver it with its
findings and evidence gaps when it meets those criteria. If the review
requires missing evidence, raise a [stop](../loop.md#stop-and-call) and
report the gap.

A missing required check keeps the Task under review open while it is
assigned for completion. The named acceptor decides whether to accept the
review.
