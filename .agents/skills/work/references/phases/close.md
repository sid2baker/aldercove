# Close

Record the named acceptor's decision or another final disposition from the
owner, and set the [Task state](../task.md#task-states): `completed` for an
accepted result, `failed` for a Task that ended without a usable result, or
`canceled` when the owner stops the Task. Record the evidence for any failed
or unmet checks. Record remaining obligations and who owns them. A pending
decision keeps the Task `returned`. A return for repair moves it to
`active`.

Use [Closeout](../methods/closeout/method.md) when the assignment requires
the end of a defined effort or accounting for its temporary resources. Finish
the closeout actions the assignment requires. Use
[Retrospective](../methods/retrospective/method.md) when the assignment asks
what to learn from the work.
