---
name: software-plan
description: "Use when a scoped software change has technical decisions, dependencies, migration, or several verifiable results. Returns a usable implementation plan for the implementation assignee, or the decisions needed to make it ready."
---

# Software Plan

## Scope

Confirm the desired behavior, exclusions, Work Contract, and source
decisions. Use [Idea](../idea/method.md) for an unsettled outcome and
[Shape](../shape/method.md) for an unclear work boundary.

## Plan or Do

Use this guidance in Plan when the Task needs an implementation
sequence. Use it in Do when the plan is the assigned result. Use the
[plan checks](references/plan-checks.md) for design, failure modes, and
Task size.

1. Inspect the affected code, callers, tests, data, interfaces, and prior
   decisions. Record current behavior with source links where it affects
   the plan. Distinguish facts, inferences, and proposed choices. Prove
   dependencies from real imports and calls, not from folder names.
2. Look for an existing solution before you design one: the repository,
   package registries, available skills and tools, and maintained open
   source. Decide whether to adopt, extend, combine, or build. Record the
   search channels that you could not use.
3. Choose the smallest complete design. Compare alternatives only for
   material decisions. For a new module or boundary, make a second design
   with a different structure, and compare the two. Cover supported
   callers and data, rollout, compatibility, and recovery where they
   affect completion. A missing rollback for an effect that cannot be
   undone is a blocker.
4. Use the [Task graph](../../task.md#task-graph) to plan assignable
   results with stable references, dependency conditions, authority, and
   acceptance criteria. Identify the integration result and who can
   decide any open trade-off. Put high-risk Tasks first.
5. Map requirements and material risks to direct checks. Name the check
   inputs, expected evidence, and required access. For each new path, name
   one realistic failure and its check.

The plan states what already exists and what is not in scope.

## Check and Deliver

Check the plan against the sources, required results, and dependencies.
Identify which Tasks can start and who can resolve each blocking decision.
Keep planned checks distinct from evidence already gathered. Check each
step: the implementer can do one clear thing from it. "To be decided" or
"handle edge cases" in a step is a gap.
Use the requested output location or the project's plan convention for
an authorized local artifact. Otherwise deliver in the response. When an
adapter or tracker update is requested and authorized, apply it only
after the plan is checked. Return the first ready Tasks, open decisions,
and any missing evidence. Implementation follows its own Work Contract.
The implementation Task compares its actual change with the planned
impact.
