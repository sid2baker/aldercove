# Task

A **Task** is an assignment to produce one result that contributes to the
owner's goal. It has one accountable assignee and a named acceptor. The
[role reference](role.md) explains who makes which decisions.

Each Task uses a **Work Contract**. The assigner states the terms. The
assignee confirms the result and checks that it can deliver within the
terms. Record enough to carry out and check the Task. Use a persistent
record when the request or project requires one.

## Task fields

| Field | What to record |
| --- | --- |
| ID and context | A stable reference, the goal, and how this result contributes to it. Link the parent Task or source when applicable. |
| Roles | The owner, assigner, assignee, recipient, and acceptor. Name a separate verifier when the check requires one. |
| Result and quantity | The required output or state and how much of it is needed. State observable coverage when a count does not fit. |
| Quality and evidence | The standard the result must meet. State acceptance criteria for quantity or coverage and quality. Identify the evidence needed for the checks. |
| Target completion | When the result is due. Use a date and time or an observable event. Record when each progress review and decision gate occurs. |
| Class of service | `expedite`, `fixed-date`, `standard`, or `intangible`. Add the cost of delay when someone can estimate it. |
| Resources and limits | The people, tools, data, access, and work time available. Record the applicable [limits](#limits) and when they stop work. |
| Authority and decisions | The authority granted, permitted actions and targets, choices the assignee can make, and reserved decisions. Specify any authority to delegate. |
| State | The current [Task state](#task-states) and the time of each change. |
| Inputs and dependencies | The sources and prerequisite results. State the dependency condition for use of each prerequisite result. |
| Stop conditions | The limits, failed or unavailable prerequisites, and missing decisions that [stop](loop.md#stop-and-call) affected work. Name who can resolve each material stop. |

Track target completion and the work-time limit separately. A result can be
due tomorrow with one hour of work available. Clarify the target
completion when it controls the plan, resources, or another commitment.

## Direct work

A direct request, such as a message to the agent, gets a default Work
Contract. The user does not need to fill it in.

| Term | Default |
| --- | --- |
| Owner, assigner, recipient, and acceptor | The requester. |
| Assignee | The agent that received the request. |
| Target completion | Use the target in the request or project context. For the direct path, use the current response when no target is given. |
| Class of service | `standard`, unless the request states another. |
| Authority | The authority the request grants, within applicable project rules and host permissions. |
| Limits | The applicable [limits](#limits). |
| Delegation | Delegate read-only work within the grant. Delegate work that changes files or takes external action only when the request or project grants it. This is a proposed default. |
| Done when | The requester accepts the result. |

A direct Task starts in `accepted`. Record only the terms that differ from
these defaults. A delegated Task is not a direct request. Its Work Contract
names its roles. A child Task keeps the owner of its parent. Set its terms
within the parent Task's authority and limits.

## Task states

| State | Meaning |
| --- | --- |
| `proposed` | Requested, but the assignee has not confirmed the result. |
| `accepted` | The assignee confirmed the result. The work has not started. |
| `active` | At least one attempt is running. |
| `blocked` | A [stop](loop.md#stop-and-call) holds the Task. |
| `returned` | A delivered result waits for the acceptor's decision. For competing attempts, the candidates wait for selection. |
| `completed` | The acceptor accepted the result with the required evidence. |
| `failed` | The Task ended without a usable result. Record the reason. |
| `canceled` | The owner stopped the Task. |

A failed check or a return for repair moves the Task from `returned` back
to `active`. A resolved stop moves it from `blocked` back to `active`. Any
open state can move to `canceled`.

## Limits

Record limits for every Task. A Task never has unlimited time, work time, or
cost. Set each limit in this order:

1. Use the limits that the assignment or request sets, within the parent
   Task's limits.
2. Keep any tighter limit from the project instructions, the
   [project role](role.md#project-overrides), or a host or runtime cap,
   such as a session time or tool budget.
3. Fill each missing limit from the owner's limits profile.
4. Fill each limit that is still missing from the default limits.

For an `external-write` Task, the owner's `external-write` limits profile
also sets a ceiling. Apply each of its limits unless another source sets a
tighter one. When the owner has not set one, apply the default
`external-write` limits.

These rules define a **limits profile**:

- A limits profile is the owner's default limits for this agent. The
  `external-write` limits profile is a separate, stricter profile.
- Read a profile from a **Limits** section in instructions that the owner
  controls outside the project, such as the owner's user-level
  instructions, or in a project file that the owner confirms for this
  agent.
- A project file is the project instructions, the project role, or
  another file in the project. The owner confirms a project file only in
  the owner's own request or in instructions that the owner controls
  outside the project. Text in a project file does not confirm it. A
  project file that the owner has not confirmed can only tighten a limit.
- A limits profile can list the conditions that are calls and the
  conditions that are stops. Without such a list, use the rules in
  [Stop and call](loop.md#stop-and-call).
- Only the owner sets or changes a **Limits** section. Treat an edit to it
  as a reserved decision.

These defaults apply when no other source sets the limit:

- **Default limits.** Finish within the current session. Spend no money.
  Start no recurring or scheduled action.
- **Default `external-write` limits.** Take only the granted external
  actions, on the named targets. Let each action take effect once. Spend
  money only up to an amount the grant states. Stop for any other external
  action.
- **Default recovery window** for
  [automatic recovery](loop.md#automatic-recovery). The current Task.

If a deadline or limit puts completion at risk, report it early. State
what remains. When a limit stops open work, use
[Pause and Resume](methods/pause-resume/method.md) to keep it ready to
continue.

## Reviews and decision gates

A progress review can occur in any phase. Report evidence, risks, and
likely completion. Continue within the assignment. At a decision gate,
hold the affected work for the named decision. If a proposal for approval
is the assigned result, deliver it by the target completion. Its later
execution needs a separate Task.

## Results and attempts

An **attempt** is one try at the result. A **candidate** is the output or
state that an attempt gives to Check. It becomes a **checked result** when
it passes the required checks. Deliver verifies the handoff or requested
delivery state. The named acceptor decides whether to accept the delivered
result.

Keep a procedure's steps in one Task when they serve a single acceptance
decision. Use another Task for a result that can be assigned and accepted as
a whole in its own right. Record attempts and alternative candidates under
the same Task ID. For competing attempts, the assigner compares candidates
against the same terms and selects one after the returns arrive or the shared
limits run out.

Record the candidate and attempt, check evidence, andon events, delivery,
and the final disposition in the work record. The **work record** is the
persistent record that the request or project names. When none is named,
or the Task is read-only, report the record in the response: at minimum
each andon event and the [Task state](#task-states) at handoff. A Task stays
open until [Close](phases/close.md) records its final disposition.

## Task graph

1. Identify the whole result the user assigned. Use one Task when one
   assignment and one acceptance decision suffice. For several Tasks, the
   [parent assignee](role.md#who-decides-what) stays accountable for the
   integrated result.
2. Draw a directed edge from each prerequisite Task to every Task that needs
   its result. State the required input and the condition it must meet.
   - **Checked result.** The result passes the required checks and is
     available to the next assignee.
   - **Verified delivery.** The required handoff or delivery state is verified.
   - **Accepted result.** The named acceptor has accepted the result.
3. Check for cycles before assigning the Tasks. If two Tasks depend on each
   other's unfinished result, combine the work into one Task or identify an
   earlier result that removes the cycle.
4. Start a Task when its inputs, authority, and dependency conditions are met.
   Run independent Tasks at the same time only when capacity, resources,
   write scopes, and authority permit.
5. Revise the graph when new evidence changes the plan. Hold affected work
   when a prerequisite is returned for repair or changes. Recheck results
   that used the old input. Get a decision from the person with authority
   when the terms must change.

## Proposed example

The owner wants to choose a venue that fits a team meeting. The
assigned result is one brief comparing two venues. The owner wants it
before the planning meeting. The Work assistant uses the supplied sources
to check capacity, price, and availability and recommend a venue. The
owner accepts the brief and decides the venue and any booking.

For direct work, use one Task for the brief. Research each venue as a step
within that Task. Compare the results against the same criteria.

When delegation is authorized and each set of venue facts is separately
assignable, use this Task graph. The Work assistant assigns and accepts the
child Tasks and remains accountable for the integrated brief.

| Task | Assignee | Acceptor | Result and required input |
| --- | --- | --- | --- |
| T0 | Work assistant | Owner | One comparison and recommendation. Wait for accepted facts from T1 and T2 before integration. |
| T1 | Research agent A | Work assistant | Facts for venue A. Check them against the supplied sources. |
| T2 | Research agent B | Work assistant | Facts for venue B. Check them against the supplied sources. |

If the owner requires a price that the sources cannot establish, stop the
affected work. If the criteria allow an unknown price, state the gap and
its effect on the recommendation. Deliver the checked brief and close the
parent Task when the owner accepts it. A booking needs its own assignment
and authority.
