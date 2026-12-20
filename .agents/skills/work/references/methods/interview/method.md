---
name: interview
description: "Use when the Task needs a shared understanding with a person about a plan, decision, specification, or idea, through questions that the person answers. Returns the person's decisions, the assumptions, and the open items with owners, confirmed by the person."
---

# Interview

**Status** — Proposed Method until the owner accepts it.

Use this Method for "grill me", "interview me", or "ask me questions
until we agree". Use [Risk Review](../risk-review/method.md) to find what
can go wrong without the person. Use [Sharpen](../sharpen/method.md) to
deepen a request. For a product idea whose outcome is not settled, use
[Idea](../idea/method.md). Its guided challenge uses this Method. Use
[Roadmap](../roadmap/method.md) when the decisions need several reviews.

## Scope

Identify the subject, the person who answers, and what the shared
understanding will support. Read the available sources first.

Facts are your work. Decisions are the person's. Look up each fact that
the sources, files, or tools can supply. Do not ask the person for it.
When a lookup takes time, start it, and ask the questions that do not
depend on it.

## Plan

Map the decisions as a tree. Each decision leads to the decisions that
depend on it. A question is **ready** when the decisions it depends on are
settled. Ask only ready questions.

## Do

Ask in rounds. Each round asks a few ready questions.

1. Select the number of questions for the round. Start with two or three.
   Ask one when the question is complex or has a large effect, or when the
   last answers were uncertain or long. Ask up to four when the questions
   are simple and do not depend on each other. These are proposed
   defaults. Do not put two questions in one round when one answer can
   change the other question.
2. Write each question with its choices. Give two to four choices that
   are different from each other. Put the recommended choice first and
   mark it, with a short reason. The person can always give another
   answer. Use the host's question tool when it has one. Otherwise, use
   this form:

```text
Q1. <question title>
<question, with the facts the person needs to decide>
  A. <recommended choice> (recommended: <reason>)
  B. <choice>
  C. <choice>
  Other: your own answer
```

3. After each round, record the answers. Update the tree. A settled
   decision makes the questions that depend on it ready. A new answer can
   also remove questions or add them.
4. Test weak answers. When an answer depends on an assumption, state the
   assumption and ask whether it holds. Interest is not demand, and a plan
   is not evidence. Challenge the strongest form of the answer, not a weak
   form.
5. Show the remaining open branches by title after each round, so the
   person can see how much is left.

The interview is done when no ready question remains, each branch of the
tree has an answer or an owner, and nothing is assumed without a label.

If the person stops answering or declines, or a limit stops the interview,
deliver the decisions so far marked as unconfirmed, and the open branches.
Use [Pause and Resume](../pause-resume/method.md) when the person will
return.

## Check and Deliver

Check that each decision is the person's answer, not your inference. Mark
each assumption. Give the person:

- the decisions, in the order of the tree;
- the assumptions, with how to test each one;
- the open items, each with an owner and the next step.

Ask the person to confirm the shared understanding. Do not act on the
result until the person confirms it. Work that uses the result is a
separate assignment unless the person asks to continue.
