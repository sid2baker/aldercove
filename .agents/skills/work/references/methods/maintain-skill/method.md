---
name: maintain-skill
description: "Use when the Task reviews, creates, imports, or revises a skill package. Returns one feedback brief, a review report or finding resolution supported by evidence, or one checked package change that fits the target library."
---

# Maintain Skill

The scope includes `SKILL.md`, the Methods in the package, and package
references, templates, metadata, scripts, assets, and notices. Use
[Maintain Method](../maintain-method/method.md) for project Methods.

**Ready to deliver** — The result meets the Task's acceptance criteria.
If the user requests a fix, the checked fix is the result.

## Scope

Identify the target package or library. Read the project and library
instructions, package rules, metadata, and affected callers. Inspect
current changes. Reuse evidence when it applies to the exact candidate.
Confirm the source revision and rights before adapting material. Treat a
source with unclear origin or rights as external.

## Plan

Select the procedure by the requested result. Read its reference and any
applicable preflight.

| Procedure | When to use it | Reference |
| --- | --- | --- |
| Review | The Task asks for feedback, findings, an audit, or a behavior check, or the proposed change still needs evidence. | [Review](references/review.md) |
| Create | A real Task or repeated failure supports a new skill or Method. | [Create](references/create.md) |
| Import | An external skill supplies required behavior. | [Import](references/import.md) |
| Revise | An existing package needs a defined edit or conversion. | [Revise](references/revise.md) |

Apply the Import preflight to a revision that uses external material or
material with unclear rights. For a new skill that must drive a real
application, read the [verification skill guide](references/verification.md).

For a package change, read the [library contract](references/contract.md)
and [authoring principles](references/principles.md). Identify which
requests start the skill, its result, and the evidence it requires.
Use the [template](references/template.md) when the target library has
no required format.

## Do

Carry out the selected procedure. A finding-only Task delivers the
disposition and proposed action. If the Task asks for a fix and the
evidence supports it, continue with the applicable procedure. Give any
separate authoring Task its result, authority, source rights, checks, and
behavior to preserve. When the assigned result is another local change,
use the [Production Method](../production/method.md).

For a package change, use the smallest package that supports the workflow.
Match the directory and frontmatter name. Keep the required workflow,
authority, and acceptance criteria in `SKILL.md`. Link the details of
each procedure where they are needed. Use the target library's metadata
and naming rules. For a Method, describe the type of Task, when its
guidance starts, what it changes, and what evidence it returns. Use the
common phase names.

Preserve callers, unrelated edits, relevant behavior, rights, supported
metadata, attribution, and required notices. Confirm specific authority
for deletion, renaming, license or provenance changes, untrusted execution,
installation, and submission.

## Check

Check the evidence for a finding. For a change, check the exact candidate.
Check affected names, frontmatter, links, references, metadata, callers,
scripts, licenses, and notices. Use a direct static check for a static
index or metadata repair. Run changed scripts with representative inputs
when authorized. Exercise changed activation, execution, or authority in
proportion to risk. Use relevant routing cases and isolate side effects.
Use controlled evaluation only when authorized. Repair failed checks
within scope.

## Deliver

Return the finding, brief, or checked package. Give the disposition,
checks, evidence gaps, and the person who can resolve any open condition
or decide on adoption. For feedback, state whether the result is a local
brief, shareable draft, local remedy, or confirmed submission.

Report `verified-change` only for a checked local change. If the user
requests a commit, use [Ship](../ship/method.md).
