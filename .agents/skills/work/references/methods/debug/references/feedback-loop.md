# Feedback loop

A feedback loop is one check that shows whether the exact failure occurs.
The diagnosis depends on it. Bisection, probes, and instrumentation all
use its result.

## Quality bar

- It fails on this failure, not on a similar one.
- It gives the same result for the same state.
- It runs fast enough to repeat many times.
- It runs without a person, or it gives the person exact steps and
  records the result.

When the loop is slow, unclear, or unstable, improve it before you test
hypotheses. Remove unrelated steps. Make the assertion match the exact
symptom. Fix inputs, time, and random values.

## Ways to build one

Try these in order. Use the first that reaches the failure.

1. A failing test at the seam that reaches the failure: unit,
   integration, or end to end.
2. An HTTP request against a running local server.
3. A command with a fixed input. Compare its output with a known good
   copy.
4. A headless browser script that drives the interface and checks the
   page, console, or network.
5. A replay of a captured request, payload, or event log through the
   failing path.
6. A small temporary harness that starts only the parts the path needs.
7. A loop of many generated inputs, when the output is sometimes wrong.
8. A bisection script that sets up a state, runs the check, and returns
   pass or fail, such as a script for `git bisect run`.
9. A comparison that runs the same input through the old and new
   versions, or two configurations, and compares the outputs.
10. A script that gives a person each step and records each result.
    Use it only when no other way is possible.

If no way reaches the failure, raise a stop. Name the access, artifact,
or instrumentation that would make a loop possible.
