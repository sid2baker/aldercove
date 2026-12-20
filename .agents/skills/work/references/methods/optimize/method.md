---
name: optimize
description: "Use when a working system must improve on one measured result and the change that improves it is not known. Returns each accepted change with before and after measurements, the rejected attempts, and the final result against the target."
---

# Optimize

**Status** — Proposed Method until the owner accepts it.

Use [Debug](../debug/method.md) to find the cause of one failure or one
slowdown. Use this Method to meet a numeric target through measured
attempts. Use [Production](../production/method.md) when the change is
already known.

## Scope and Plan

1. Find a case that shows the problem in realistic conditions, such as
   data size, history, state, and concurrency. If no case shows it, fix the
   case first.
2. Set one measure, the direction that is better, and a stop condition.
   Make the stop condition a target and a minimum number of attempts, so
   that one early lucky result cannot end the work. Use the owner's numbers
   when given.
3. Build the measurement and show that it can tell a slow case from a fast
   one. If you later find that the measurement is wrong, raise a stop. Make
   it report its error count and the amount of work done. Then do not change
   it. One command gives the measure, as a median of repeated runs.
4. Record the baseline and a passing run of the checks that must keep
   passing.

## Do

1. Keep a record of each attempt: the hypothesis, the change, the result
   before and after, the checks, and whether you kept or reverted it.
   Read the record before each attempt.
2. Base each hypothesis on a named mechanism, not on a general idea. For
   speed, use the order of the
   [performance case](../debug/references/cases.md#performance).
3. Make one change per attempt. Measure it, and run the required checks.
   Keep the change only when the measure improves by more than the
   variation and the checks pass. Otherwise, revert the whole change.
4. When several attempts in a row fail, change the type of hypothesis,
   combine near misses, or read the source again before you stop.
   Correctness and simplicity come before the number. Keep a
   simplification that holds the measure.
5. Stop when the stop condition is met, when the limits are reached, or
   when the remaining ideas cost more than their likely benefit. Do not
   change the target or the measurement to meet the stop condition.

## Check and Deliver

Check the final state with the unchanged measurement and the required
checks. Give the recipient the measure and target, the baseline and final
values with the change in percent, the number of attempts kept and
reverted, each accepted change, the attempt record, and the next idea to
try.
