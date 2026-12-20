# Process documentation inbox material

Use the inbox and categories in the documentation layout from
[Scope](../method.md#scope).
Process the items the user selects. For a targeted request without a
selection, use the oldest `new` item whose source and required evidence
are available. Process the full inbox when the assignment covers it or
authorizes maintenance of the whole documentation system.

1. Read the item, its intake record, provenance, related assets, and links.
   Identify the reader question or task it can support.
2. Check material claims against current code, tests, configuration, accepted
   decisions, or other authoritative project sources. Separate observed facts,
   intended behavior, settled decisions, and unresolved questions.
3. Select the category by its [document contract](contract.md). Update an
   existing page when it already owns the subject. Split or combine material
   only when that improves its use and preserves relevant information.
4. Give a reviewed document a title, purpose, supported status, last-reviewed
   date, evidence links, and related document links. Preserve the project's
   established format.
5. Move a standalone item and its assets to a free path in the selected
   category. When you update an existing page, archive the source item
   with its provenance and link the updated page in the intake log.
   Repair affected links and consumers. Record the destination, review
   result, and date in the index and intake log as applicable.
6. If material is historical, superseded, contradictory, or cannot be verified,
   preserve it in the archive with its provenance, review date, status, and
   a clear warning that it is not current authority. Use the archive
   category in the selected layout. Repair consumers and record the destination.
   Do not invent facts or delete history.
7. Leave an item in the inbox as `blocked` only when a required decision,
   permission, fixed-path consumer, or missing evidence prevents both normal
   placement and safe archival. Raise a [stop](../../../loop.md#stop-and-call)
   for that item. Record the blocker, the person responsible, and the next
   action.

## Check completion

Verify the destination content, assets, links, index, intake record, and diff.
Report the evidence used and each claim that remains unverified. For a
targeted request, verify the disposition of each selected item. Leave
unselected items in place.

For full-inbox work, report the inbox clear only when the established intake
log is the only file left. Use `README.md` as the default log name.

Report each blocked item with the reason, the person responsible, and the
next action. Keep assigned work on blocked items open.
