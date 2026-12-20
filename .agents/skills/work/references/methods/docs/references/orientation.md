# Project orientation

Read this reference when the documentation request is to set up, audit,
refresh, or capture the scoped `AGENTS.md` and entry-point `README.md` files.

**Result** — The scoped files give people and agents a checked path into
the project. An audit gives a report with evidence.

**Ready to deliver** — Each changed instruction and factual claim has
evidence and the correct scope. Applicable commands, links, files, and the
final change pass their checks. Record the destination or blocker for
knowledge that belongs elsewhere.

## Assignment

Resolve the target project and scope from the current request. A knowledge
handoff or a checked README can supply a candidate result. Ask only when
more than one target remains possible or a conflict needs a decision about
behavior, safety, approval, published content, or ownership.

Limit local edits to the
`AGENTS.md` and `README.md` files in the Work Contract. Refer file removal,
unresolved product intent, published contracts, and changes to safety or
approval limits to the person with authority.

Read the active project instructions, the root README when present, Git status
when available, and the existing instruction and README hierarchy through the
requested scope.
Inspect only the configuration, scripts, CI, tests, package metadata, and
documents needed to check unverified content. Preserve unrelated and concurrent
work.

## Select the route

Infer the route from ordinary language:

- **Set up:** Create the missing root orientation files. Add a nested file only
  when one subtree has its own audience, entry point, or work rules.
- **Audit:** Report missing, stale, broad, duplicate, conflicting, misplaced,
  or unsupported orientation without changing files.
- **Refresh:** Reconcile current orientation files with project evidence while
  preserving useful structure, voice, local rules, and unrelated edits.
- **Capture:** Decide whether one supplied fact belongs in an orientation file.
  Add it at the narrowest correct scope or route it to its proper owner.

Use [Technical Writing](../../technical-writing/method.md) to write or review
one named README when the orientation set stays the same. Use
[Maintain](maintain.md) to check claims across selected documents.

## Select the files

The root `AGENTS.md` and root `README.md` are the default orientation pair.
On every run, inspect the current folder boundaries before selecting files. Do
not assume that the existing orientation files are complete. For each relevant
folder, decide whether it needs `AGENTS.md`, `README.md`, both files, or neither
file.

Any write route can create a missing orientation file when the folder has a
distinct audience, entry point, work rules, or command set that an existing
file does not serve. File creation is not limited to the Set up route. Do not
create a file only to make the repository structure look complete.

Create or update a nested file only when its directory has an independent
package, service, application, audience, setup, command set, or operating rule.
Do not create a nested README only to mirror a nested `AGENTS.md`.

Treat the index and the Docs workflow section in the selected layout,
other documentation indexes, generated files, vendored files, and
sections that name another workflow as their owner as fixed-path or owned
content. Audit them for conflicts. Send a change request to their owner
when the assignment does not include that content.

## Decide where content belongs

Put content in `AGENTS.md` only when it is project-specific, durable,
actionable, supported, and automatically relevant to future agent work in its
scope. Good examples include non-obvious validation commands, safe local
permissions, approval limits, directory conventions, and important
compatibility, security, or data boundaries.

Put content in an entry-point README when a person needs it to identify, use,
run, navigate, or contribute to the project or subtree. The root README can
include:

- the project name, purpose, audience, and material status;
- the smallest verified setup or usage path;
- common run, test, or development commands;
- a short map of non-obvious entry points; and
- links to detailed docs, contribution rules, security policy, and license.

A nested README states what the subtree does, how it relates to the parent,
which local commands apply, and where the reader goes next. Omit empty sections
and template filler.

If one fact serves both readers and agents, choose one primary owner and link
from the other file. The README normally owns project purpose, public usage,
and the human quick start. `AGENTS.md` normally owns agent-only work rules,
validation selection, safe action limits, and approval boundaries.

Route other information by its primary use:

- General reference, explanation, decisions, and reusable lessons belong in
  the project's documentation system.
- A procedure used only for one task type belongs in an on-demand workflow.
- A deterministic rule belongs in a test, linter, or CI check when the project
  can enforce it there.
- Current progress and future work belong in the active task or plan.

If removing proposed content would not change a material reader or agent
action, omit it.

## Write complementary files

- Put common guidance at the root and local differences in the nearest scope.
  Do not copy inherited rules into descendants.
- Lead each README with what the project is and the first useful action. Keep
  background after the working path.
- State conditions before actions. Use direct commands, active voice, current
  project terms, and exact paths, flags, and symbol names.
- Show the working directory, prerequisites, and expected result when a command
  is not self-explanatory. Run a safe narrow command when practical. Never claim
  that an unrun command passed.
- Use conditional links. Tell the reader or agent when the linked document is
  relevant instead of requiring every document for every task.
- Preserve badges, notices, attribution, public links, and useful established
  structure. Do not add a full repository tree, a changelog, or a general docs
  index unless that file already owns it.
- Remove repeated generic prompts, obsolete workarounds, unsupported claims,
  and broad rules that create unrelated work.

Treat supplied notes and conversation text as claims, not proof.

## Exchange writing and project knowledge

For a separate writing Task, give the assignee the target path, audience,
purpose, facts and sources, required sections, voice, content to preserve,
checks, and authority. Check the returned README against these terms and
the applicable `AGENTS.md` files before using it.

If knowledge belongs outside the orientation files, use [Record](record.md)
for an authorized capture. Give the recipient the subject, purpose for later
work, content, evidence, related documents, and status. Include the proposed
capture in the report when the assignment is read-only.

## Verify and report

Read the final orientation set from root to leaf. Check scope, precedence,
conflicts, duplication, local links, commands, paths, examples, badges, and
material claims. For each consequential rule, consider one intended case, one
safe counterexample, and one unrelated case. Narrow the rule if it applies
outside the intended case.

Run the narrowest applicable checks and inspect the final diff. Confirm that a
repeat does not add duplicate sections or files. Report the route, target root,
files created or updated, evidence checked, commands run, writing and knowledge
handoffs, unresolved decisions, and untested behavior. For an audit, report
findings and evidence. Report a verified change only after its checks pass.
