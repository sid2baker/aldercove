# Evidence guide

## Evidence strength

State the level that each material claim reached. A higher level gives
stronger evidence. Go as high as the claim needs and the cost permits.

1. **Stated.** Someone says that it is true. This is not evidence alone.
2. **Located.** A real `file:line`, record, or source passage supports it.
3. **Traced.** You followed the failure path step by step, and it cannot
   reach the bad result.
4. **Run.** A script or test calls the real code and fails if the claim
   is wrong.
5. **Observed.** You produced the result in the running target.

For a change, name the one fact that makes it safe, and prove that fact.
Keep confirmed risks and cleared risks in separate lists. A search that
finds nothing is a result. Report it with what you searched.

## Evidence by result type

| Claim | Evidence that is enough | Evidence that is not enough |
| --- | --- | --- |
| Tests pass. | New output of the full required suite with zero failures and a nonzero test count. | An earlier run, a partial run, or exit code 0 alone. |
| The build works. | A new build of the exact candidate. | A lint or type check. |
| A defect is fixed. | The original failing check now passes. | A new test that never failed. |
| A regression test protects the fix. | The test fails when you revert the fix and passes with it. | The test passes once. |
| A delegated Task is done. | The actual changes, such as the version-control diff, and their checks. | The assignee's report. |
| Requirements are met. | Each requirement checked line by line against the candidate. | A summary of the work. |
| The interface works. | The page in the running app after it loads: screenshot, page structure, console, and network. | Source code alone. |
| Performance changed. | Same-machine baseline and candidate runs with median and range. | One run of each. |
| A document is correct. | Each material claim, link, and command checked against its source. | A read-through. |
| A plan is ready. | Each requirement and risk mapped to a Task and a check. | A list of steps. |

Treat "should", "probably", and "seems" in a report as signs of a missing
check.

## States to check

For a result that people use, check the main path and these states as
they apply: loading, empty, error, success, disabled, long content, and
missing content. Check each supported screen size and input method. Check
keyboard focus, zoom, and screen-reader names. Fix functional defects
before cosmetic ones.

## Baseline and candidate

For a claim that something changed, run the old state and the new state
with the same command, data, and environment. Compare the raw outputs. If
there is no baseline, or another difference could explain the result,
the verdict is unknown.

## False passes

Each of these changes a check instead of the result. Each needs a
decision from the person with authority. Report it. Do not do it to get
a pass.

- Remove, skip, or disable a test.
- Make a timeout, limit, or tolerance wider.
- Add a retry to a failing check.
- Make an assertion weaker.
- Add a suppression or ignore rule.
- Catch and hide an error.
- Make a new expected output from incorrect output.
- Change the acceptance text instead of the result.

A repair of an intermittent test states the failure rate before and after.
