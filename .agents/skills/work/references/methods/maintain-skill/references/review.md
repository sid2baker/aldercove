# Review a skill or Method

Check the coverage the Task requires. For a scoped audit, account for
every requested item in one report. Include supported findings and
explicit evidence gaps. Use supplied feedback or findings as inputs.
For open-ended maintenance with no supplied finding, select one supported
finding within scope.

- For feedback, use the [feedback guide](feedback.md). A short brief
  in the conversation is the default result.
- For audits or lessons that use named chats or a defined project and
  date range, use the [chat evidence guide](chats.md).
- For a library finding, compare observed behavior with the applicable
  [contract](contract.md). Record the observation, evidence, consequence,
  and likely maintainer.
- For a behavior review, check the exact skill against supplied or
  proposed cases. Use isolated temporary checks when authorized. Use the
  [behavior evaluation guide](evaluation.md) for a controlled comparison.

Group findings by the assumption that causes them. One wrong premise
can cause many findings. For instruction text, a case that the stated
condition already decides is not a defect. When a second review of the
same text finds more cases, make one correction for the class.

Distinguish a reusable defect, failure to follow correct instructions, a
stale installed copy, a local preference, and useful behavior to preserve.

## Select a disposition

Identify the smallest correction and who can make it. Compare relevant
packages by their results, triggers, checks, authority, and recipients.
Use metadata to find those packages when it helps. Use existing packages
alone or together when they can provide the result. Recommend an adjustment
or consolidation when the finding supports it. Propose a new package only
when the result needs a separate package.

| Disposition | When to use it |
| --- | --- |
| Refine | The current package needs a change to meet its contract. |
| Consolidate | Several packages cover the same result. |
| Reclassify | The library classifies the skill incorrectly. |
| Retire | Evidence shows the package is obsolete, unsafe, or has no distinct use. |
| Route | The work needs a separate Task for authoring or conversion. |
| Reject | The evidence does not support the finding. |
| Defer | A required decision, evidence source, or authority is missing. |

Return the disposition, evidence, and proposed action for a finding-only
request. When the Task includes an authorized correction, use the
[applicable procedure](../method.md#plan) and check the result.
