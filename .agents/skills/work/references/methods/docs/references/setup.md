# Set up project documentation

Use this operation to establish the documentation structure and collect
unprocessed documents. Leave their content, classification, and review
for the inbox operation.

Use the documentation layout from [Scope](../method.md#scope).
Preserve its established file and folder paths. Limit setup to what the
assignment needs.

## Inspect and select

- Inventory prose and supporting assets in the requested documentation locations.
  Search links and build configuration for consumers. An extension or category
  folder does not prove documentation status or prior review. Collect only
  unprocessed material within the assignment.
- Preserve root entry points, policies, licenses, changelogs, all agent
  instruction files, generated or vendored documents, installed skills, and
  separate repositories. Exclude source, tests, fixtures, and dependencies. Do
  not follow symbolic links outside the project.
- Include unprocessed category documents on first setup. On repeats, retain
  inbox contents and processed documents. Preserve and report documents whose
  prior setup state is unclear.
- Retain files needed at fixed paths by builds, websites, published URLs, or
  package consumers unless the same change preserves those uses. Log each
  exception and reason.
- Show a short inventory and proposed moves before the writes. Then carry
  out routine moves. Bring a conflict about content, behavior,
  instructions, or a required path to the person with authority.

## Create and collect

1. Create the needed setup files in the selected layout. The default
   names are `AGENTS.md`, `README.md`, and `inbox/README.md`. Use the
   [instructions template](../templates/agents.md). Preserve existing
   rules and roles. Use the [role template](../templates/role.md) for a
   new `ROLE.md` in the selected root when there is no applicable role.
   Link an existing role from the index when its path must stay fixed.
   Add missing guidance to one section about the documentation workflow in `AGENTS.md`.
   Reuse that section on repeat runs. Bring any rule conflict or incompatible
   file at a setup path to the person with authority.
2. Preserve useful index content. Link to the rules, role, inbox, existing
   processed documents, and fixed-path exceptions. For full setup, add a
   missing documentation index link to the project README. Create category
   folders only during processing.
3. Preserve the intake log. Record original path, actual destination, intake
   date, status, and exceptions with reasons.
4. Map individual inventoried files into the selected inbox, preserving
   each source path relative to the project root. Reserve setup and
   instruction files. Exclude the selected inbox and the [project Methods
   directory](../../../registry.md#method-directory) from collection.
   Keep each move out of its source directory's descendants.
5. Check each destination. Never overwrite or discard either file. Choose a
   free numeric suffix for a collision and record the actual destination.
6. Record a content hash before each move. Move the current file, including
   local edits, and verify its content at the destination. Never restore from
   Git or stage changes automatically.
7. Repair affected relative links in moved and referring files, including
   assets, fragments, and reference-style links. Preserve external URLs. Limit
   content changes to path repairs. Leave a document in place if a required
   consumer cannot be preserved, and log why.
8. Record completed moves. After an interruption, reconcile sources,
   destinations, and intake records before continuing. Preserve differing
   copies.

Verify that the setup files agree, every inventoried item is moved, retained, or
unresolved, assets and local edits are accounted for, and a repeat is safe.
State that inbox contents still need review.
