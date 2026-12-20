# Agent environment

Use this guide when the retrospective asks what to improve in the agent's
environment. Read the transcripts and the records of the
effort as primary sources. Return candidates in order of severity. Each
change to the environment needs its own Task.

| Area | Look for | Use when |
| --- | --- | --- |
| Navigation | A pointer that would have found the right file sooner. | The work took long to find information. |
| Automated checks | A test, type, or lint rule that would have caught a mistake. Check first for a check that exists but does not run. A project with no automated checks is a finding. | The agent made a mistake that a check could catch. |
| Standards | A rule for the reviewer. Make a fixed pattern into a check, not a rule. | The review missed a mistake. |
| Project instructions | Text that belongs in a check, a standard, or a linked document. | The instructions are long. |
| Tool cost | Tool calls that cost much and can be simpler. | A tool call was expensive. |
| No-ops | Instructions that do not change behavior. | The instructions are long. |
| Information access | Logs or read access that the agent did not have. | Missing information blocked the work. |

Put rules for review with the reviewer, who has more free context than the
implementer. Keep project instructions short. Use them mostly for
pointers to other files.
