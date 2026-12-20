---
name: understand
description: "Use when the Task needs evidence about a current condition, cause, or existing process, or a factual answer from sources. Returns a supported account or the specific evidence gap."
---

# Understand

Use [Debug](../debug/method.md) for a software or agent failure,
[Sitrep](../sitrep/method.md) for Git state, and
[Research](../research/method.md) for a choice among options.

1. Define the question, what the answer will support, and which evidence
   could settle it. Inspect the target. Keep it read-only for fact-finding.
2. Use primary evidence where available. For a process, trace an actual
   input through its steps and handoffs. For a failure, compare an affected
   case with a relevant working case. For several sources, identify points
   of agreement, conflicts, and limits in coverage.
3. Rank sources. The current system, code, and records come before
   documents that describe them. Official sources come before secondary
   ones. Check that a source applies to the version in use. Report each
   conflict between sources. Do not choose one without a reason.
4. Check each material claim. Give each claim one confidence level, and
   use wording that matches it:

| Level | Basis | Wording |
| --- | --- | --- |
| Direct | A source states it explicitly. | "This is X because ..." with the citation. |
| Supported | Several indirect sources agree. | "The evidence points to X: ..." with each source. |
| Inferred | It follows from the evidence, but no source states it. | "X is likely, because ..." |
| Speculative | It fits, but evidence is weak. | "X is possible. It needs ..." |
| Unknown | The search found no evidence. | "Unknown. I searched ..." |

   Record a search that found nothing, with what you searched. Mark a
   claim that you could not check as unverified. State unavailable
   evidence that could change the conclusion.

Return the account and evidence to the recipient. Use a checked finding
to set the terms when the Task needs it for Scope. Use it as the candidate
in Do when the account is the assigned result.
