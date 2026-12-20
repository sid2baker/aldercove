# Method registry

Use this registry when a Task in the [loop](loop.md) needs a specific
procedure or check. Find a Method by its result and the judgment it needs.
Apply the parts that fit the current condition. A Method can guide several
phases.

Apply [reserved aliases](#reserved-aliases) first. Use a named built-in
Method when the user selects it. For other requests, match the result to the
most specific applicable Method. Check for a matching [project
Method](#project-methods) when the project root is clear. When several fit
and the choice materially changes the result, ask the person who can decide.
When the work must run with no person present, add
[Drive](methods/drive/method.md) to the Method for the result. When there is
no clear match, use the phase guide, or
[Production](methods/production/method.md) as its table row states. Read the
selected Method and the references its procedure needs.

## `$work help`

For exact `$work help`, show the built-in Methods below with their purpose
and example requests. End after the menu.

## Reserved aliases

Match the complete invocation in the host's form. Use the goal and target
from context when they are clear. Ask for any missing goal or target. An
alias selects a Method. Authority comes from the Work Contract.

| Exact invocation | Method |
| --- | --- |
| `$work close` | [Closeout](methods/closeout/method.md) |
| `$work work` | [Production](methods/production/method.md) |

When the invocation contains more words, route by the named Method or
requested result. Use the [Close phase](phases/close.md) to record the
final disposition of one Task.

## Built-in Methods

| Method | Use when the Task needs | Example request |
| --- | --- | --- |
| [Closeout](methods/closeout/method.md) | A closeout proposal or an authorized end to a defined effort. | `$work list the actions needed to close this effort` |
| [Debug](methods/debug/method.md) | A supported cause or an authorized repair for a software or agent failure. | `$work explain why this test fails` |
| [Docs](methods/docs/method.md) | Project documentation setup, inbox processing, knowledge capture, maintenance, or orientation. | `$work maintain the project documentation and process its inbox` |
| [Drive](methods/drive/method.md) | The rules for one Task that runs with no person present until a checkable stop condition passes. Use it with the Method for the result. | `$work drive this until all required tests pass; I am away until morning` |
| [Idea](methods/idea/method.md) | A decision about a proposed result, its purpose, or who it serves. | `$work challenge this product idea before we build it` |
| [Interview](methods/interview/method.md) | A shared understanding with a person, through rounds of questions with recommended answers. | `$work grill me on this hiring plan until we agree` |
| [Lead](methods/lead/method.md) | Authorized delegation and integration of Task results. | `$work delegate these research Tasks and combine the results` |
| [Maintain Method](methods/maintain-method/method.md) | A new, reviewed, or revised project Method. | `$work maintain-method create a vendor review Method for this project` |
| [Maintain Skill](methods/maintain-skill/method.md) | A skill package review, creation, import, or revision. | `$work add our handoff review as a Method in this skill package` |
| [Optimize](methods/optimize/method.md) | A measured improvement to a working system when the change that improves it is not known. | `$work cut the report build time in half` |
| [Pause and Resume](methods/pause-resume/method.md) | A resume note that lets open work continue later or with another assignee, or a confirmed resume point from such a note. | `$work pause this work so another agent can continue it tomorrow` |
| [Production](methods/production/method.md) | Production or repair that needs a procedure beyond the phase guide, such as several checkable steps or affected users or callers. | `$work correct the invoice handoff and check that both teams can use it` |
| [Prototype](methods/prototype/method.md) | A decision on a design or behavior question, made by a person who judges a temporary prototype. | `$work prototype two layouts for the intake page so I can pick one` |
| [Reframe](methods/reframe/method.md) | A checked comparison of approaches for a clear outcome when an alternative to the suggested solution could materially improve the result or reduce cost or risk. | `$work reframe the proposal to add a required team field to reduce misrouted requests` |
| [Research](methods/research/method.md) | A recommendation among options, judged against stated criteria. | `$work compare these two vendors and recommend one` |
| [Retrospective](methods/retrospective/method.md) | Lessons from a finished or stopped effort: differences between plan and outcome, causes, and proposed changes. | `$work run a retrospective on the office move project` |
| [Review Response](methods/review-response/method.md) | A verdict and action for each finding in a review that someone already gave. | `$work address the review comments on this pull request` |
| [Risk Review](methods/risk-review/method.md) | The risks of a plan, decision, or change before someone commits to it. | `$work find what could go wrong with this event plan before we book it` |
| [Roadmap](methods/roadmap/method.md) | A decision roadmap when dependent decisions need several reviews. | `$work map the launch decisions across three reviews` |
| [Routine](methods/routine/method.md) | A local routine to inspect, define, validate, or run. | `$work list the local routines` |
| [Shape](methods/shape/method.md) | A bounded work brief or a plan that fits one planning session. | `$work scope this change and make a plan` |
| [Sharpen](methods/sharpen/method.md) | A deeper version of a request, with the same goal, before work starts. | `$work sharpen this request before you start` |
| [Ship](methods/ship/method.md) | A checked Git change in the exact delivery state the user requests. | `$work commit this verified change` |
| [Show Me](methods/show-me/method.md) | A visual explanation of a relationship, sequence, or structure. | `$work show how the support request moves between teams` |
| [Sitrep](methods/sitrep/method.md) | A local or remote Git state report for one or more active repositories. | `$work report the local and remote repository state` |
| [Software Plan](methods/software-plan/method.md) | A grounded implementation plan for a scoped software change with technical decisions or dependencies. | `$work plan this software migration and its verification` |
| [Technical Writing](methods/technical-writing/method.md) | A draft, edit, or review of one technical document. | `$work turn these notes into a decision brief` |
| [Understand](methods/understand/method.md) | A general project status report or another factual answer based on evidence. | `$work status report - show what is done, open, or blocked in this project` |
| [Verify](methods/verify/method.md) | A verdict on an exact candidate or a source review with findings. | `$work review this API source for security defects` |

## Project Methods

Use [Maintain Method](methods/maintain-method/method.md) to create, review,
or revise project Methods.

### Method directory

When the project root is clear, use the project Methods directory that the
active project instructions specify, relative to the project root. Use
`.work/methods/` if the instructions do not specify a directory. Use the
selected directory for lookup and maintenance.

Check that the resolved directory is inside the project. Before you read
or write a Method file, check that its resolved path is inside that directory.

### File format

Each project Method is one Markdown file named `<name>.md`. Its YAML
frontmatter has a `name` equal to the filename stem and a `description`
that states when it applies and what result it produces. A built-in
Method uses the same frontmatter, with a `name` equal to its folder name.
Names start with a lowercase letter and use lowercase letters, digits, and
single hyphens between parts. Keep Method names distinct from the skill
name `work` and the lowercase [phase names](loop.md). For project Methods,
also reserve `help`, the [alias names](#reserved-aliases), and the `name`
of each [built-in Method](#built-in-methods).

### Select and use

If the requested result is a new or revised project Method, or findings
about its definition, use [Maintain Method](methods/maintain-method/method.md).
Select the project Method itself when the Task needs the result its
procedure produces.

Use a named built-in Method or reserved alias before considering project
files. Look for project Methods in the selected [directory](#method-directory).

When the user names a project Method to use, check the named file. If it is
missing or invalid, report the gap. For an unnamed request, inspect only
frontmatter from direct files with valid names. Use the descriptions to
find a clear match by assigned result.

## Guided learning

When the user wants guided learning or practice and Tutor is available, say
“Ask the tutor by typing `$tutor` in this chat.” For a specific question,
suggest `$tutor <question>`. The user starts Tutor. When Tutor is not available,
say so. Continue any authorized Tasks that can proceed independently.

Use the [routing cases](routing.md) to review changes to the registry or
the loop.
