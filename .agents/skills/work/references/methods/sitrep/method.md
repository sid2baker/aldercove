---
name: sitrep
description: "Use when the Task needs an evidence-based report of local or remote Git state for one or more active repositories. Returns the smallest report that supports the recipient's decision."
---

# Sitrep

Use [Understand](../understand/method.md) for general project status.

## Scope and Do

1. Resolve the requested repository, worktrees, or configured set of
   repositories. For a named folder of projects without a project list,
   inspect only its direct children. Exclude reference and dependency
   copies unless the assignment includes them.
2. Inspect each root once. Check the branch, worktrees, local changes,
   upstream, ahead or behind state, and relevant unpublished work. Keep
   worktree cleanliness, branch state, and remote status distinct.
3. Check remote state when the result needs it and the Work Contract
   permits access. Prefer a read that leaves local references intact.
   Refresh local references only within the grant. Check only relevant
   pull requests or other open work the request needs.

## Check and Deliver

Check each material statement against the named repository or worktree.
Distinguish cached upstream information from observed remote state.
Mark live state as unknown when current evidence is unavailable. Give
the recipient the names, state, and material decision or evidence gap.
Use a table when several roots need comparison. Link relevant remote
items where authorized. Keep repair in its own assignment.
