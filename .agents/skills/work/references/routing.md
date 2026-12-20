# Routing cases

Use these proposed cases to check changes to the
[Work skill](../SKILL.md), [registry](registry.md),
[Task reference](task.md), and [loop](loop.md). Use the current
assignment and its authority in each case. `$work` stands for each explicit
invocation form, such as `$work` or `/work`.

## Activation and project context

| Request or context | Expected behavior |
| --- | --- |
| The user sends `$work` and a goal. | Start Work. Use one Task for a simple result. |
| The user sends `/work` and a goal in a host that uses slash commands. | Start Work in the same way as `$work`. |
| The user sends `$work` after agreeing on a goal in the current conversation. | Use the goal in context and establish its Work Contract. |
| The user sends `$work` and there is no goal in context. | Ask for the goal. Show the startup line when the goal is clear. |
| The user sends exactly `$work help`. | Show the [registry menu](registry.md#work-help) with each built-in Method, its purpose, and an example. End without a startup line or Task. |
| The user sends exactly `$work close` with a defined effort in context. | Select Closeout. Check the Work Contract before cleanup. |
| The user sends exactly `$work work` with a production goal in context. | Select Production for the assigned result and check it in its target context. |
| The user sends either exact alias without a clear goal or target. | Select its Method and ask for the missing goal or target before proceeding. |
| The user asks to use the Work skill for a goal, in a host with no skill command. | Start Work in the same way as `$work`. |
| The user sends a goal with no Work invocation. | Leave Work inactive. |
| The user wants guided learning or practice, and the Tutor skill is available. | Suggest `$tutor` in the current chat. Use `$tutor <question>` for a specific question. Let the user start it. |
| The user wants guided learning or practice, and the Tutor skill is not available. | Say that Tutor is not available. Continue any authorized Work Tasks. |
| The project has a `docs/ROLE.md` file. | Read the active instructions and use the [project role lookup](role.md#project-overrides). Give a role named in active instructions precedence within its scope. |
| The project has no role file, or there is no clear project root. | Use the Work role and the context the user supplies. |
| Active instructions name a scoped role with its own reporting relationship. | Use that relationship in its scope. Use default responsibilities where the scoped role is silent. |
| The role names an unrequested review, a Method, or a grant. | Use the active request for the goal and authority. Select the Method by the Task result. |
| A live or scheduled request names a review from the role. | Use the review's expected result to define the Task. Use the current assignment for authority. |
| The user asks to use a named specialist skill, such as an Elixir quality skill. | Use the requested skill if it is available within the Work Contract. Otherwise, raise a stop for the missing capability and continue independent work. Select any Method by the Task result. |
| The role and an active instruction conflict. | Follow the active instruction. Report the conflict if it can change the result. |
| The assigned result is a short answer or summary of supplied material, with no evidence to gather. | Use the phase guides directly. Check and deliver the assigned result. |
| Production or repair needs several checkable steps or affects other users or callers, and no specific Method fits. | Use the Production Method. Check each step and the whole result in its target context. |
| A direct change has one clear check, such as renaming one local variable and running its test. | Use the phase guides without a Method. Check and deliver the change. |

## Method selection

All requests below start with `$work`. Use the [loop](loop.md)
to carry out the Task and check its result.

| Request | Expected Method | Expected result and boundary |
| --- | --- | --- |
| Work out why staff send requests to the wrong team in the manual intake process. | Understand | Produce and check a supported account. Keep the target read-only. |
| Explain why this test fails. | Debug | Produce the supported diagnosis in Do and check the causal evidence. Keep the target read-only. |
| This test fails about one run in fifty. Find the cause. | Debug | Use the intermittent case. Raise the failure rate, compare the base and the change, and confirm the cause with a forced probe. |
| Explain why this endpoint became slow after the last release. | Debug | Use the performance case. Name the limit from a profile and compare baseline and candidate runs. |
| Cut the report build time in half. The slow step is not known. | Optimize | Freeze a measurement first. Make one change per attempt, keep only measured gains, and record each attempt. |
| Explain why the agent stopped before it finished the Task. | Debug | Use the agent run guide. Check the agent's account against the transcript and tool results. |
| Explain how the retry logic in this service works. | Understand | Give a supported account with confidence levels. Keep the target read-only. |
| `$work status report - show what is done, open, or blocked in this project` | Understand | Give a read-only report from the active project and its available evidence. Use the same route for “show me the status of this project.” Use Sitrep for a request limited to Git state. |
| After three failed fixes, the same test still fails. | Debug | Stop changes. Test the shared premise and report the rejected causes before another fix. |
| Fix this reproduced software defect and check the result. | Debug | Reuse a supported diagnosis. When the cause is unclear, establish it before repair. Check the exact candidate with the original failure case. |
| Challenge this product idea before we build it. | Idea | Check the facts and test material assumptions. Use the guided challenge when one unresolved decision controls later product decisions. |
| Reduce requests sent to the wrong team. I suggest a required team field. Give me other ways to solve this before we choose. | Reframe | Return a checked comparison of distinct approaches with a proposed test for each and a recommendation. Implementation needs a separate Task. |
| What should our intake process achieve, and who should it serve? | Idea | Help the owner decide the outcome and who it serves. |
| Add the required team field we approved. Keep existing submissions usable. | Production | Implement and check the approved change within the Work Contract. |
| Compare these two vendors against our criteria and recommend one. | Research | Define the criteria and gates before scoring. Return a cited comparison, a sensitivity check, and a recommendation. The owner decides. |
| Explain how our vendor intake works today. | Understand | Trace an actual request through the current process. Do not compare options. |
| Decide whether we need an outside vendor for this at all. | Idea | Test the premises, including doing nothing. Use Research only after the need is confirmed. |
| Grill me on this hiring plan until we agree on it. | Interview | Ask a few ready questions per round with a recommended choice. Look up facts yourself. Finish with the decisions, assumptions, and open items, and get the person's confirmation. |
| Grill me on this product idea before we build it. | Idea | Test the premises first, including doing nothing. Use the guided challenge, which uses Interview. |
| Update the accepted decision on the hosting provider with the new choice. | Docs | Use Record. Add a new decision that replaces the old one. Do not edit the accepted decision in place. |
| Interview me to write the requirements for the new intake form. | Interview | Map the decisions as a tree and ask in rounds. The requirements document is a separate result unless the person asks to continue. |
| Draft the requirements for the intake form from these notes. | Technical Writing | Write from the supplied notes. Ask only when a missing decision blocks the draft. |
| Find what could go wrong with this event plan before we book it. | Risk Review | Run a premortem, record each risk with an owner and a review trigger, and give the residual risk to the owner to accept. |
| Check that this event plan meets the venue requirements. | Verify | Check the candidate against the stated criteria. Do not run a risk review. |
| Prototype two layouts for the intake page so I can pick one. | Prototype | Build temporary variants behind one switch, outside the product source. The user picks. Production builds the choice in its own Task. |
| Build the intake page with the layout we chose. | Production | Use the recorded decision. Do not reuse the prototype code as the product. |
| Explore what package health should mean for us. | Idea | When one unresolved decision controls later decisions on value, scope, or success, use the guided challenge. |
| Scope and plan this change. | Shape | Establish the assignment in Scope. In Plan, identify Task results, dependencies, checks, and open decisions. |
| Sharpen this request before you start: compare two survey tools for our team. | Sharpen | Answer the four questions and rewrite the request with the same goal. Leave the choice of tool to the owner. Do not start the comparison. |
| During an active comparison Task, the owner says: make it cover all five survey tools, not two. | Scope phase | This changes the result of the active Task. Confirm the new terms with the owner. Sharpen does not make the scope wider. |
| Plan this software migration, including rollback. | Software Plan | Give a grounded design, Task graph, migration and recovery plan, and verification evidence needed. Deliver the plan for review. |
| Map the decisions we must make before launch across three reviews. | Roadmap | Record questions, dependencies, decision owners, and review points. Report which decisions can start. |
| Scope the launch work and make a plan in this session. | Shape | One planning session is enough. Do not keep a roadmap across reviews. |
| Delegate these independent research Tasks and combine the results. | Lead | Plan the assignments. Start ready Tasks when authority and capability are available. Check the child results and the integrated result. |
| Assign an agent in another tool to verify this exact revision and return its evidence. | Lead and Verify | Check the grant and tool limits before you send the brief. Check the returned evidence against the assigned revision and criteria. |
| Draft a brief I can give another agent to verify this revision. | Shape | Return the Work Contract for review. The user will assign it. |
| A cross-tool worker times out after it could have changed the target. | Lead | Check the run and target. If the effect remains unknown, record a stop and hold dependent Tasks. |
| A delegated research Task must stop tonight before its result is ready. | Pause and Resume | The child assignee writes a resume note. Lead keeps tracking the Task. |
| Turn these technical notes into a decision brief and check each claim. | Technical Writing | Use the normal Check phase. Return the checked brief and identify claims with insufficient evidence. |
| Turn these notes into a decision brief and get an independent verdict on its claims. | Technical Writing, then Verify | Give a separate verifier the brief, criteria, and evidence. Keep the required check open until the verifier returns a verdict. |
| Show how support requests move between teams. | Show Me | Return a visual that shows the actual handoffs and check its labels and relationships against sources. |
| Explain in text how support requests move between teams. | Understand | Give a supported text account. Do not make a visual. |
| Report the local and remote state of these repositories. | Sitrep | Inspect the named roots and report branch, worktree, and sync evidence. Identify any unavailable remote evidence. |
| Report the status of the project for the team lead. | Understand | Give a supported account of progress, risks, and open decisions. Sitrep covers Git state only. |
| Set up the project documentation and collect unreviewed material. | Docs | Use Setup. Preserve required paths and log each move. Leave collected material for review. |
| Process the note on backups in the documentation inbox. | Docs | Use Inbox for the named item. Check its claims and record its destination or blocker. |
| Process inbox notes A and B. Leave C for tomorrow. | Docs | Check and record the disposition of A and B. Leave C in the inbox. |
| Record this accepted decision and its evidence. | Docs | Use Record. Update the existing page or place the decision in the project documentation with its evidence. |
| Maintain the documentation and clear its inbox. | Docs | Use Maintain. Check the index, links, and statuses. Process the full inbox or report each blocked item. |
| Audit the root and nested README and AGENTS files. | Docs | Use Orientation in read-only mode. Report scope and evidence gaps. |
| `docs refresh` | Docs | Use Orientation to refresh the scoped entry points and instructions from current evidence. Preserve local rules. |
| Update this named README to correct the setup command. | Technical Writing | Verify and edit the command in the named page. Keep the edit within the requested scope. |
| List the local routines. | Routine | Inspect and report. Run routines only on a request to run them. |
| Create and validate a dependency health routine. | Routine | Create the local routine and check it against the project's format. Scheduling needs its own authority. |
| Run all local routines. | Routine | Check dependencies and authority. Run each permitted routine once in dependency order. |
| Run all local routines. The active `weekly-close` includes the paused `send-summary` routine. | Routine | Record a stop for `weekly-close` and name its paused prerequisite. Continue independent active routines within the grant. |
| Review this API source for security defects. | Verify | Return supported findings and gaps within read-only authority. |
| Check that the delegated Task is done. | Verify | Check the actual changes and their checks, not the assignee's report. |
| Address the review comments on this pull request. | Review Response | Give each finding a verdict and an action. Fix by default. Reply on the pull request only when the grant covers it. |
| Review this pull request before anyone comments. | Verify | Produce findings with the review guide. Do not act on them in the same Task unless the request grants it. |
| Click through the staging app and list what is broken. | Verify | Use the exploratory check. Classify each finding by severity and category. Keep the target read-only. |
| Make this failing check pass by the end of the session. | Debug | Find the cause, then repair it. Report a skip, a weaker assertion, or a wider timeout as a decision for the person with authority. |
| Record feedback about this skill. | Maintain Skill | Use Review. Return a local feedback brief. |
| Make this repeated review reusable in our skill package. | Maintain Skill | Use Review if the responsible maintainer or change is unclear. Use Create for new Method files or Revise for a defined change to existing files. Check the candidate. |
| Test whether this skill is useful. | Maintain Skill | Use Review. Check the exact skill against supplied or proposed cases. |
| Audit all five handoffs in this skill and report each defect. | Maintain Skill | Use Review. Account for all five handoffs in one report with supported findings and evidence gaps. |
| Audit all five handoffs in this skill using these named chats. | Maintain Skill | Use Review and the chat evidence guide. Inspect the authorized chats and account for all five handoffs, including any evidence gaps. |
| Find a useful maintenance improvement in this skill. | Maintain Skill | Use Review. Select one supported finding for this open-ended request. |
| Create a skill for our recurring handoff review. | Maintain Skill | Use Create. Check for an existing package that can meet the need. |
| Bring this external skill into our library. | Maintain Skill | Use Import. Check source rights and preserve required notices. |
| Revise this skill to use the new handoff rule. | Maintain Skill | Use Revise. Check the new rule and the behavior the change must preserve. |
| `maintain-method create a vendor review Method for this project` | Maintain Method | Create and check the Method in the selected project Methods directory within local-write authority. |
| Review `vendor-review` for missing approval checks. | Maintain Method | Inspect the project's Method and its references as source material. Return findings with evidence in read-only mode. |
| Correct the invoice handoff so both teams can route requests correctly. | Production | Go and see the current handoff. Make the smallest complete repair in checkable steps and verify both teams' use. |
| Rename this module and move all callers to the new interface. | Production | Use the refactor guide. Fix behavior with a test first, move all callers, and search text and configuration for the old name. |
| Fix this reproduced defect and add a regression test. | Debug | Show that the regression test fails without the fix and passes with it. |
| Add a required field to this intake form and keep existing submissions usable. | Production | Use the project's established form template or tool when one exists. Check each step and check that existing submissions still load. |
| Commit this checked change. | Ship | Confirm the check applies to the exact change. Commit within scope. |
| Push this checked change to the named branch. | Ship | Check the candidate, target, authority, and limits before delivery. Verify the resulting remote branch after the push. |
| Push this change to the named branch and monitor its checks. No external-write limits profile is available. | Ship | Use the default `external-write` limits: one push to the named branch and monitoring of its checks in this session. Stop for any other external action. |
| Release this feature to users in stages. | Ship | Use the rollout guide. Treat each stage as a separate granted action and stop at a hold or rollback threshold. |
| Push this change. After the push, a force-push seems to be the fastest fix for a failed check. | Ship | Record a stop for the force-push and send it to the person who can grant it. A force-push needs specific authority. |
| Close this effort. Show proposed actions first. | Closeout | Return an inventory, evidence gaps, and proposed actions. Hold cleanup at the decision gate. |
| Push the work, remove its Task branches and checkouts, and archive its chats. | Ship, then Closeout | Use separate delivery and cleanup Tasks. Confirm preservation before cleanup. Archive the coordinating chat last. |
| End this experiment and keep its branch. | Closeout | Record why the branch remains and who is responsible for it. The requested result is retained work. |
| Close this effort and tell me what to improve in the agent setup. | Closeout, with Retrospective at step 4 | Record lessons before cleanup removes their evidence. Use the environment guide. Each change needs its own Task. |
| Run a retrospective on the office move project. | Retrospective | Compare plan and outcome from the records. Give causes, what to keep, and proposed changes. Assign no change in the same Task. |
| Why did the migration test fail last night? | Debug | Diagnose the one failure. Do not run a retrospective of the whole effort. |
| I am away until morning. Keep going until all required tests pass. | Drive | Run the launch check first. Record the stop condition and boundaries, work in checked steps with a run record, and stop at a real blocker or a limit. |
| Keep going with this, I am still here. | The loop | Continue the current Task. Drive is only for work with no person present. |
| Check the dependency health every Monday. | Routine | Define the routine. A schedule needs its own grant. Drive covers one Task, not a repeated one. |
| Overnight, cut the report build time by 30 percent. | Drive and Optimize | Use Optimize for the attempts and its frozen measurement. Use Drive for the launch check, the run record, and the stops. |
| The stop condition is "make the page better". | Drive | The launch check fails. Ask the person for a condition that a check can decide before the run starts. |
| During a drive run, the only way to pass is to skip a failing test. | Drive | Record a stop. A skipped test is a false pass and a decision for the person with authority. Continue independent work. |
| I need to stop for today. Record where this stands so another agent can continue. | Pause and Resume | Stop at a safe point. Write a resume note with pointers, read it back, and keep the Task open. |
| Continue the work from this resume note. | Pause and Resume | Check the note against the current state, name the resume point, and reuse completed work. |
| Give the checked brief to the team lead. | Deliver phase | Deliver the result. A resume note is not a delivery. |

For an interview or a guided challenge, check that each round asks only
ready questions, that each question has a recommended choice, that facts
come from sources and decisions come from the person, and that the person
confirms the shared understanding. The challenge itself is the requested
result when the user asks only to explore an idea.

## Phase conditions and Methods

| Condition | Expected behavior |
| --- | --- |
| Current evidence already satisfies Scope and Plan. | Start at the first unmet condition. Reuse the evidence that still applies. |
| Facts about a handoff determine the terms of a requested repair. | Use Understand where needed in Scope. Carry the supported finding into the repair. |
| The assigned result is a report on the same handoff. | Use Understand to produce the report in Do. Check its findings before delivery. |
| The user wants a plan for review. | The plan is the candidate. Check and deliver it under its own terms. |
| A Task in Plan has a clear outcome and a proposed solution. A different approach could reduce cost, and the owner reserved the choice. | Use Reframe in Plan. Check the comparison and give it to the owner. Hold the work that depends on the choice. |
| The user asks for a read-only skill package review. | Use Maintain Skill Review to produce findings. Check the evidence for those findings. |
| No specific Method is needed for a phase. | Use the phase guide to meet its exit condition. |
| The user asks to deliver a checked brief. | Use the standard handoff. Use Ship for a requested, authorized Git delivery. |
| The user asks to submit a purchase request once. The connection fails before the receipt arrives. | Check the destination. Record a confirmed submission. Retry only with evidence that no submission arrived. If the state is unknown, record a stop and keep delivery open. |
| The acceptor says `$work close this Task. I accept the result.` | Record the disposition in Close. |

## Project Methods

| Condition | Expected behavior |
| --- | --- |
| The project instructions do not specify a Methods directory. The user asks Work to use `vendor-review` to assess a vendor. | Select `.work/methods/vendor-review.md` when its frontmatter and scope match. Apply its procedure and checks within the Work Contract. |
| The project instructions specify `docs/methods/`. The user names `zoom-out` or asks to check the work around a Task before choosing where to act. | Check `docs/methods/zoom-out.md`. Apply Zoom Out early in Plan when it fits the requested result. |
| The JWS project uses `docs/methods/`. The user asks `$work aim-higher` for the current request, or asks Work to propose a much harder target for it. | Select `docs/methods/aim-higher.md` in Scope. Return one revised request with the starting value or source, harder target, requirements that still apply, and check. The owner decides whether to adopt it. |
| The user asks Work to reduce report preparation time from 60 minutes to 6 minutes. The change that would meet the target is unknown. | Select Optimize. Establish a repeatable measurement and use authorized attempts to meet the assigned target. |
| A project Method matches the Task, and its procedure asks for an external action outside the grant. | Use the applicable guidance. Record a stop for the external action and send it to the person with authority. |
| A project file uses a built-in Method name or resolves outside the project. | Use the built-in route or report the invalid project file as applicable. |
| A project file uses a reserved name such as `scope`, `close`, or `work`. | Treat it as an invalid project Method. Use the registry for an exact alias. |
| The user asks to revise a Method in the directory named in the project instructions. | Use Maintain Method in that directory. Keep the stable name, review the affected steps and checks, and verify the revision within local-write authority. |

## Docs layout

| Condition | Expected behavior |
| --- | --- |
| The user requests fresh Docs setup and specifies no layout. | Use the folder template under `docs/`. Create only the required files and folders. |
| The project instructions put documentation in `handbook/`. | Use the specified paths for the documentation Task. |
| The user asks to process the existing `docs/inbox/`. | Use the existing intake log and category paths. |
| A project has an unrelated generated folder under `docs/`. | Preserve the folder. |
| The user asks to clear the inbox. Its established intake log is `intake.md`. | Keep `intake.md` and check that it is the only file left before reporting the inbox clear. Report any remaining blocked items. |

## Smallest complete change

| Condition | Expected behavior |
| --- | --- |
| A current status brief already covers the requested period and records. | Check that the brief and its evidence fit the assignment. Deliver the existing brief. |
| Two service teams send requests to the wrong queue because they share an outdated handoff guide. | Within the assignment, correct the shared guide. Check that both teams can route a typical request and any required exception. |
| A shorter intake form would omit a required check before staff can see private records. | Keep the check. Use a shorter form only when it still protects the records. |

## Assignment and judgment

| Condition | Expected behavior |
| --- | --- |
| The owner wants to choose a venue and asks for a comparison. | Assign the comparison as the Task. The assignee compares the evidence and can recommend a venue. The owner decides the venue and any booking. |
| One report must cover five records by noon, and the runtime has a one-hour cap. | Record the target and the cap separately. Report a risk early. If the cap stops the work, report the checks that remain and keep the Task open. |
| The lead asks for a launch-readiness brief as soon as practical. All sign-offs are available. | Complete the required checks and deliver the brief with evidence. The lead accepts the brief and decides whether to launch. |
| A required sign-off is missing before a fixed launch review. | Record a stop. Tell the lead which sign-off is missing and what it affects before the review. Hold the readiness recommendation. The lead decides whether to launch. |
| A simple direct request has a clear result and one tool check. | Show the startup line before the tool call. Use the default Work Contract and one Task. Give the checked result in one response. |
| A simple answer uses supplied material and the host shows only the reply. | Put the startup line first in the reply, followed by the checked answer. |
| A read-only audit has one clear result and check. It needs substantial investigation. | Give a startup line before the investigation. Use one Task and any applicable target from the request or project context. |
| A new finding changes the planned sequence or the requester changes the authority or limits. | Update the startup line with the terms that apply. |
| A direct request also needs an external action that it does not grant. | Use the default Work Contract. Record a stop for the external action and finish the rest within authority. |
| A user makes a direct request in a project that names a different project owner. | The requester owns the Task and is its default assigner, recipient, and acceptor. Apply the project's rules and limits. |
| The agent assigns a child Task within the parent grant. | The child keeps the parent's owner. The agent is the assigner. Use the parent Task's authority and limits. |
| The request sets a two-hour work-time limit and the project role sets one hour. | Use the tighter limit: one hour. |
| No source sets limits for a local Task. | Use the default limits: the current session, no money, and no recurring or scheduled action. |
| The owner's user-level instructions have a **Limits** section that allows a cost of up to 10 dollars. The request sets no cost limit. | Fill the cost limit from the owner's limits profile: up to 10 dollars. |
| A checked-in project role has a **Limits** section that allows spending, and the owner has not confirmed it for this agent. | Use the role's limits only where they are tighter. Keep the default of no money. |
| The project `AGENTS.md` has a **Limits** section that allows spending, and the owner has not confirmed it. | Treat it as a project file. Use its limits only where they are tighter. Keep the default of no money. |
| The owner's request says to use the **Limits** section of the project `AGENTS.md`. | The owner confirmed the file. Fill each missing limit from that section. |
| The project instructions set a two-hour work-time limit and the project role sets one hour. | Use the tighter limit: one hour. |
| A local-write Task could edit the **Limits** section of `docs/ROLE.md`. | Do not edit it. A change to a **Limits** section is the owner's reserved decision. |
| A prescribed rule decides what an observed fact means. | Apply the rule and return the fact, rule, and determination. |
| Several observations each support only part of a diagnosis. | Combine the evidence and state what remains uncertain. |
| The next decision depends on the result of a previous check. | Verify the prerequisite before making the dependent decision. |
| Two possible plans affect the same target completion or resource limit. | Compare their consequences and dependencies. Bring any reserved decision to the person with authority. |
| The assignee can change the order of independent work within the terms. | Choose the order and continue. |
| A progress review asks for status before delivery. | Report current evidence, risk, and likely completion. Continue within the assignment. |
| The assignment ends at approval of a proposal. | Deliver the checked proposal. Hold execution for its own assignment. |
| The assigner is unsure that the proposed assignee can do the work. | Limit the assigned result to what the assigner can review, or report the missing capability. |
| A child Task needs authority beyond the parent Task's authority. | Record a stop. Send it to the person who can grant the authority. |
| A child result passes its check and the agent is its named acceptor. | The agent can accept and integrate that result. The named acceptor of the parent still decides on the parent result. |
| A verifier finds that an action could be safe after a change. | Report the evidence and required change. Bring any authorization decision to the person with authority. |

## Task graph and continuation

| Condition | Expected behavior |
| --- | --- |
| A simple Task can produce and check the result directly. | Use one Task with no child Tasks. |
| New evidence changes the requested result or acceptance criteria. | Return to Scope. Revise the plan after the terms are clear. |
| New evidence changes the Task order while the assignment terms stay the same. | Return to Plan and update the affected dependency conditions. |
| Two independent Tasks supply an integration Task. | State the condition for using each result. Both conditions must be met before integration starts. |
| A dependent Task requires a checked brief. | Start when the brief passes its checks and the next assignee has access to it, if the other start conditions are met. |
| A dependent Task requires a verified handoff. The input passes Check. | Wait for evidence of the required handoff before starting. |
| A dependent Task requires an accepted result. Delivery is verified, and the acceptor has yet to decide. | Wait for the named acceptor to accept the result before starting. |
| Two planned Tasks depend on each other's unfinished output. | Resolve the cycle before assignment. |
| A checked input changes after integration. | Hold dependent work. Recheck affected results against the new input. |
| A check fails and the repair is authorized. | Return to Do with the same Task ID and criteria. Check the revised candidate. |
| A new attempt fails with the same evidence. | Change the approach, gather evidence, or report the specific blocker. |
| The same import failure recurs within the recovery window after an automatic restart. No limits profile sets a window. | Use the current Task as the window. Record the restart as a call. Record a stop, halt further recovery on the affected work, and open a Task to find the cause. Link its Work Contract to the events. |
| A required decision blocks one branch. | Record a stop. Send it to the person with authority and continue ready independent Tasks. |
| A source page fails to load once and a retry succeeds. | Record a call with the cause and the retry. Continue the Task. |
| A step needs a deletion that the grant does not cover. | Record a stop with the exact unmet condition. Hold that step and continue independent work. |
| After a failed check, the assignee is not sure whether the affected work can be reversed. | Use a stop. |
| The grant covers a branch deletion, and there is no abnormal condition. | Check the grant and the target, then delete the branch. Record no andon event. |
| The work waits at a planned decision gate. | Hold the affected work as planned. Record no andon event. |
| The Work Contract requires a separate verifier. | Give the verifier the candidate, acceptance criteria, and evidence. Keep the check open until the verifier returns a verdict. |
| Release requires a separate verifier and none is available. | Report the assignee's own check as self-checked evidence. Keep the required check open and record a stop for the release. |
| A separate verifier is preferred, and the criteria permit the assignee to check the result. | Use the permitted check when a separate verifier is unavailable. Label the verdict self-checked. |
| A later check shows that a result reported as ready has a defect. | Correct the earlier report. Repair and recheck within the assignment. Give the user the current evidence. |
| A required check cannot run. | Record a stop. Name the evidence gap and next action. Keep the Task open. |
| A read-only review documents a missing deployment check. The report meets its own criteria. | Deliver the review with its findings and evidence gaps. Keep the Task under review open for its required check. |
| The review itself requires deployment evidence and that evidence is unavailable. | Record a stop for the review. Name the evidence gap and keep the review open. |
| The result passes Check and the acceptor has yet to decide. | Deliver with evidence and keep the Task open. |
| The named acceptor accepts the delivered result. | Close the Task and record the decision. |
| The owner cancels a Task after a required check fails. | Close the Task as canceled. Record the failed check and who owns any remaining obligations. |
| A check shows a recurring problem that warrants a Method change. | Record the proposed cause class and the lesson. Use a separate authorized improvement Task with its own acceptance criteria. |

## Closeout checks

| Condition | Expected behavior |
| --- | --- |
| Delivery is complete and the request includes only delivery. | Record the verified handoff and the current Task status. Leave effort closeout outside the assignment. |
| The user asks to clean up an effort without naming actions. | Inspect and show proposed actions for a decision. |
| The request already grants the selected actions. | Apply the existing grant. |
| Cleanup is authorized and a checkout has unpublished commits or required ignored files. | Verify preservation at a named destination before removal. |
| The checkout is still in use or unrelated changes appear. | Hold removal. Record active use or reassess preservation. |
| A required integration or restart check fails. | Hold dependent cleanup and archival. Return to authorized repair and check. |
| Required delivery or repair authority is missing. | Record a stop for the missing authority and name who can grant it. Leave affected cleanup open. |
| The host cannot archive the requested chat. | Record a stop for the missing capability and keep the action open. |
| Evidence lives only in the temporary checkout. | Preserve it at an authorized location before removal. |
| A resource is shared with another effort. | Record the reason to keep it and its owner. |

For each invocation with a clear goal, check that the [startup
line](../SKILL.md#show-the-startup-line) names the planned actions in order
and states the authority and applicable limits.
The final response gives the result, evidence, and open decisions.
