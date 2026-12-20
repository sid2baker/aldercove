# Review guide

Use this guide for a source review, a code review, or any review whose
result is a set of findings.

## Find

1. Make a neutral map first: what the candidate is, what it must do, and
   its main claims. Then judge it.
2. Keep two questions apart: does it meet the project's standards, and
   does it do what the specification requires. One answer must not hide
   the other.
3. Treat a defect as a class. Search the sibling call sites and inputs for
   the same defect. Rate the class by its worst case.
4. Test whether the tests can catch a defect. When the Work Contract
   permits writes to a temporary copy, invert one condition in that copy
   and run the suite. If the suite still passes, report a finding. Do not
   change the candidate. Without that permission, report the probe as a
   check that did not run.
5. Look for silent failures: errors that are caught and hidden, fallbacks
   that return empty results, lost stack traces, and missing timeouts or
   rollback.

## Admit a finding

Before you report a finding, answer each question. If an answer is "no"
or "not sure", lower the severity or drop the finding.

- Can I cite the exact location?
- Can I name the input or state and the bad result?
- Did I read the callers and the context?
- Can I defend the severity?

A high-severity finding also needs a reason why the existing guards do
not stop it. Do not report a preference for a different approach to a
settled decision. Zero findings is a valid result.

## Severity

| Severity | Meaning |
| --- | --- |
| Blocker | The intended case is wrong, or the defect can lose data, bypass a trust boundary, or spend money without a limit. |
| Should fix | A real defect that a user or caller will meet. |
| Minor | Everything else. A minor finding does not block. |

Label a defect that existed before the change apart from a new
regression. State strengths that the recipient must keep.

## Report

For each finding, give the location, the input or state, the bad result,
the evidence and its [strength](evidence.md#evidence-strength), the
severity, and a bounded fix. When you are not sure, give a conditional
finding: "If X, then Y. The evidence needed is Z."
