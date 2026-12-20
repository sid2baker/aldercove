# Refactor and migration

A refactor changes structure and keeps behavior. A migration moves
callers from one interface to another.

1. Fix the current behavior first with a characterization test or a
   comparison harness. A type check does not fix behavior.
2. Remove before you add. Delete code that no caller uses when the
   assignment permits it.
3. Move all callers and delete the old interface in one change when you
   can. When callers cannot move at once, add the new interface, move the
   callers, and then remove the old interface. Remove each temporary
   adapter in the last step.
4. After a rename, search text, documents, configuration, and strings for
   the old name.
5. Prove that behavior did not change on the real result. If the change
   does not make the code easier to read or change, revert it.
