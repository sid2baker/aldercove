# Local routine format

Use one Markdown file per routine. An optional `README.md` is the index.
Name a definition `<id>.md`. Start it with frontmatter like this example.

```yaml
---
id: dependency-health
status: active
authority: read-only
---
```

Use a unique lowercase hyphenated ID. Set the status to `active` or
`paused`. State the maximum effect as `read-only`, `local-write`,
`external-write`, or `destructive`. A destructive action still needs
specific authority from the current Work Contract.

State the required result, trigger, scope, inputs, steps, findings
criteria, acceptance evidence, and recipient. Preserve the project's
established field names. Use `## Includes` for an ordered list of exact
routine IDs when one routine uses other routines. A composite can use
inclusions, its own steps, or both. Reserve `all` for run selection.

Keep the recurring procedure in the definition. Return run evidence and
findings through the current Task or an authorized project record.
