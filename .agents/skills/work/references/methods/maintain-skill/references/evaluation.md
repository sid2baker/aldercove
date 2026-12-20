# Behavior evaluation

Use a controlled comparison when the Task needs evidence that a skill or
Method changes behavior. Run evaluations only when authorized.

1. Run each case with the candidate and with a baseline at the same time.
   For a new skill, the baseline is no skill. For a revision, the baseline
   is the earlier version.
2. Write each case as a real request. Do not put words such as "test",
   "evaluation", or "rubric" in it.
3. For routing, make the cases that must not start the skill near misses:
   requests that look similar and need a different route. Select the
   description on cases that you did not use to write it.
4. Read the transcripts, not only the outputs. Remove instructions that
   cause wasted work. When each run writes the same helper, add it to the
   package as a script.
5. For a tool or connector, write about ten realistic questions. Each one
   needs several tool calls, uses only read-only operations, does not
   depend on another question, and has one answer that you can check and
   that you know in advance.
6. Grade from the files and actions that the run produced, not from the
   agent's report. When a separate judge is available, do not tell it
   which result is the candidate.
