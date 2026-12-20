# Library contract

Use this contract to design a reusable skill. Apply the target library's
stricter rules. Combine fields when their meaning stays clear.

| Part                  | Required information                                                                                                                                                                                    |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Result                | The required result, recipient, and observable acceptance criteria. Include intent when it changes the work.                                                                                            |
| Activation            | The stable name, recognizable trigger, and direct-use path. State a boundary when a nearby skill receives similar requests.                                                                             |
| Assignment            | Required inputs and safe defaults for the [Task](../../../task.md). Include applicable authority, limits, checks, and stop conditions.                                                                  |
| Work                  | Order, dependency conditions, decision gates, coverage, recovery, and handoff. Identify specialist knowledge when it affects the result. Leave valid choices to the assignee.                           |
| Authority             | Source, target, allowed actions, exclusions, and reserved decisions. A child Task uses only the authority granted by its parent Task.                                                                   |
| Responsibility        | The [roles](../../../role.md#who-decides-what) that affect execution or acceptance. The assignee of the parent Task integrates child results. The verifier supplies evidence, and the acceptor decides. |
| Checks                | Mechanical checks for the package. Behavior checks for changed activation, execution, authority, or use of results. Evidence for the exact candidate.                                                   |
| Information placement | Keep the result, acceptance criteria, protocol, key routes, and limits inline. Link branch detail where the reader needs it.                                                                            |

Use the [loop](../../../loop.md) for continuation and recovery.
For a Method, define the Task result and the phases where the Method
supplies procedures or checks.

## Faceted metadata

Use these fields when the target library uses `kata.skill/v1`.
Keep the standard Agent Skills fields `name` and `description` at the top
level. Store facets under `metadata` as strings.

| Field                  | Meaning                                                                                                                                                      |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `schema`               | `kata.skill/v1`                                                                                                                                              |
| `subject`              | Knowledge domain needed to judge the result.                                                                                                                 |
| `practice`             | Kind of work done.                                                                                                                                           |
| `object`               | Main thing examined or changed.                                                                                                                              |
| `profile`              | `bounded-execution`, `coordination`, `system-design`, or `direction`.                                                                                        |
| `authority`            | Highest normal effect on an in-scope target. Use the library's action classes. Examples are `read-only`, `local-write`, `external-write`, and `destructive`. |
| `consumes`, `produces` | Comma-separated strings of stable input and output types.                                                                                                    |
| Execution profile      | Model, tools, budget, memory, and review frequency, when the library records these and evidence supports them.                                               |

Use lowercase hyphenated identifiers for subject, practice, object, inputs,
and outputs. Reuse the library's existing values for equivalent work.
Use `general` only when specialist judgments do not materially change the
check. An input and output match suggests a handoff. Check the receiving
assignment before routing to it.

State which inputs are alternatives or required together, and which route
produces each output. Claim `verified-change` only for a checked local change
that can go to a commit decision. Host hints can use a documented metadata
key such as `kata-argument-hint`. A host can ignore such hints.

Select the profile by the assignment. Bounded execution yields one result
within known terms. Coordination integrates assignments. System design
defines reusable structures or rules. Direction sets objectives and limits
for future assignments. For a skill with several supported profiles, state
the condition that selects each one.

Metadata describes expected use. The current assignment grants actual
authority. Isolated temporary checks can preserve a read-only target.
