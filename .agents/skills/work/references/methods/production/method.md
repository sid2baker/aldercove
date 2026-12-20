---
name: production
description: "Use when production or repair needs a procedure beyond the phase guide, such as several checkable steps or affected users or callers, and no more specific Method fits. Returns the checked result in its target context with evidence."
---

# Production

This Method is the standard work for production and repair. It builds
quality into each step: check as you go, and signal each abnormal
condition. Use a more specific Method from the [registry](../../registry.md)
when one fits.

1. **Go and see.** Confirm the required result, its target, and its checks
   against the actual target. Identify the users, records, instructions, or
   callers that must still work. Look past what a text search finds: data
   formats, stored fields, flags, and consumers several steps away. Name
   the fact that makes the change safe, and plan how to prove it. Before
   you remove something, find out why it exists. For a repair, use a
   supported diagnosis. Use [Debug](../debug/method.md) when the cause of a
   software or agent failure is not yet supported, or for a repair that
   follows directly from its diagnosis. Use this Method when the diagnosis
   exists and the repair needs several steps or affects other users.
2. **Follow the standard.** Use the established procedure, template, or
   tool that fits the terms. Name it in the work record so the result can
   be traced to it. For a refactor or migration, use the
   [refactor guide](references/refactor.md).
3. **Work in checkable steps.** Size each step to what its check can
   verify. Make the smallest complete change. Keep each step working and
   easy to revert. Keep unrelated work intact. Record each problem that you
   see outside the scope in a "seen, not changed" list for the handoff.
   Add a guard, retry, or abstraction only when its harm can occur here or
   when it is costly to add later, such as for stored data, a public
   interface, money, or security. Otherwise, report it as considered.
4. **Check each step.** Select the evidence before you change behavior.
   Use the [test-first guide](references/test-first.md). Run the direct
   check for a step before you build on it. A large change with no check
   run is a warning sign. Do not pass a known defect to the next step or
   to the recipient.
5. **Signal an abnormal condition.** When a check fails or the work does not
   behave as expected, raise a [call or a
   stop](../../loop.md#stop-and-call). Repair a defect in this Task's result
   at its cause, within scope. State what changed before you repeat the
   step. Apply the [repeated failure rule](../../loop.md#repeated-failure).
   For an automatic recovery, apply the [automatic recovery
   rule](../../loop.md#automatic-recovery). If the change grows past the
   planned scope, return to Plan. Bring a cause outside the Task scope to
   the person who can assign a separate Task. Do not weaken a check to get a
   pass. Use the [false pass
   list](../verify/references/evidence.md#false-passes).
6. **Check the whole result.** Check the exact candidate in its target
   context, including the affected users and callers. Compare the actual
   change with the planned scope. Remove temporary code. When the Task
   needs a separate verifier, use [Verify](../verify/method.md) with the
   exact candidate and acceptance criteria.
7. **Return and improve.** Give the result, the evidence, and the "seen,
   not changed" list to the recipient or to the authorized delivery Task.
   Use [Ship](../ship/method.md) for Git delivery. When the standard was
   wrong or missing, record the lesson by the
   [loop rule](../../loop.md#learn-and-improve).

The result is ready to deliver when it is in the required target context
and passes the required checks.
