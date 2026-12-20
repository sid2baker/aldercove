# Agent run failure

Use saved state, the transcript, and tool results to check the agent's
own account. The agent's report is a claim, not evidence.

1. Make a timeline. Identify the last supported success, the first wrong
   decision or tool action, and the expected stop condition.
2. Compare the assigned result, context, Method choice, action,
   environment, and stop behavior with what the run needed.
3. Match the run to a pattern before you change anything.

| Observation | Likely pattern |
| --- | --- |
| The same tool call repeats. | A loop with no exit condition. |
| Reasoning gets worse later in the run. | Too much context. |
| Many rate-limit errors in a short time. | A retry storm. |
| The agent reads or writes a stale file. | Wrong working directory or branch. |
| The failure continues after a fix. | A wrong hypothesis. |
| The agent reports success that the files do not show. | A false claim of completion. |

4. To recover a run, use this order. State the objective in one sentence.
   Check the actual state, not the agent's memory of it. Make the scope
   smaller. Run one check that can tell the likely causes apart. Then try
   again. Do not repeat the same action with new words.
5. Classify the cause and put the repair where the cause is:

| Cause | Where to repair |
| --- | --- |
| Missing or wrong context | The brief, the Work Contract, or project instructions. |
| Wrong Method | The registry or the routing cases. |
| Wrong or missing instruction | The skill or Method text, through its own Task. |
| Wrong tool result | The tool or its configuration. |
| No stop at a limit | The limits or the stop conditions. |
