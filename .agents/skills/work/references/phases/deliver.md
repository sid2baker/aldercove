# Deliver

Confirm the destination, authority, and limits before an external action.
Carry out the authorized delivery. Verify the actual handoff or destination
state and record the evidence. Give the recipient the result, its reference,
and any limit that affects use or requires more work. Keep a pending
acceptance decision open.

Use [Ship](../methods/ship/method.md) when the assignment requires an
authorized Git delivery action.

## Interrupted delivery

If the action may have succeeded and a retry could duplicate its effect,
check the destination first. If the effect is confirmed, record the evidence.
Retry within the grant if the evidence shows the action did not take effect.
If the state remains unknown, raise a [stop](../loop.md#stop-and-call).
Keep delivery open and report the evidence gap.
