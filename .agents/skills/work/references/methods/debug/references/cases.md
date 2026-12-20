# Special cases

**Status** — Proposed defaults until the owner accepts them.

## Intermittent fault

"Intermittent" describes the symptom. It is not a cause.

1. Increase the failure rate before you look for the cause. Repeat the
   check 10 to 100 times. Add load, or widen timing windows. A failure
   rate of half the runs is easy to diagnose. A rate of one in a hundred
   is not.
2. Run the same repeated check on the base version and on the change.
   This shows whether the cause is inside or outside the change.
3. Sort the likely cause: timing, test order or shared state,
   environment, an external dependency, or resource limits.
4. Find a probe that makes the failure occur each time. Without such a
   probe, the cause is not confirmed.
5. Replace fixed delays with waits on the actual condition.
6. Confirm a repair with the failure rate before and after, from the
   same number of runs. One passing run is not evidence.

## Test pollution

When a test fails only after other tests run, an earlier test leaves bad
state. Bisect the earlier tests by halves until one test causes the
failure. Fix the test that leaves the state, not the test that fails.

## Race

Force the order of operations that causes the failure. Then check the
invariant with several concurrent writers. A smaller time window between
a check and an action is not a fix.

## Performance

1. Write the claim before you measure: which measure, under which load,
   with which limit.
2. Measure a baseline under fixed conditions. Profile and name the part
   that limits speed. Ask why the result is not twice as fast. If you
   cannot name the limit, the result is inconclusive.
3. Change one thing per measurement. Measure end to end, and confirm that
   the work actually ran. Count errors.
4. Alternate the old and new versions at least five times. Report the
   median and the range. A difference smaller than the variation is "no
   measurable change".
5. Check the result against limits. For example, removing 10 percent of
   the time gives at most about 11 percent more speed.
6. Try the cheapest change first: do not do the work, do not repeat it,
   do less, do it later, do it at the same time as other work, or do it
   with a cheaper operation.

To meet a numeric target through measured attempts, use
[Optimize](../../optimize/method.md).

## Changed score

When an evaluation score or other measured result gets worse, bisect the
inputs and versions. Treat versions with the same inputs as one step. Use
a cheap scorer to narrow the range before you use an expensive one.
