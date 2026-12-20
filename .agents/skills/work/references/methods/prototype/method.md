---
name: prototype
description: "Use when a design or behavior question costs much to answer wrongly and a cheap sketch cannot settle it. Returns a decision from the person who judged a throwaway prototype, the evidence, and the prototype location."
---

# Prototype

**Status** — Proposed Method until the owner accepts it.

A prototype is temporary work that answers one question. The answer is
the result. The prototype is not a product. Use
[Production](../production/method.md) to build the selected direction.

## Scope

1. State the decision that the prototype must support, such as which
   layout, which interaction, or which behavior. If there is no decision,
   do not build a prototype.
2. Decide how the person will judge it. Judge a flow or state model by
   using it. Judge a layout or appearance by seeing it at real quality. Do
   not fake the part that is under test.
3. Identify the person who decides. A prototype needs a person to judge
   it. If no person is available, raise a [stop](../../loop.md#stop-and-call).
   Do not decide in place of that person.

## Do

1. Build in a separate location that shows clearly that the work is
   temporary. Keep it out of the product source and out of the main
   branch.
2. Use the lightest means that shows the question: a single page, a short
   script, or an isolated route. Make it start with one command. Keep state
   in memory unless storage is the question.
3. Skip tests, error handling, and structure that the question does not
   need.
4. Show the full relevant state after each action, so that the person can
   see what changed.
5. To compare options, put them behind one control that switches between
   labeled variants. Include an option that the person did not ask for when
   it can change the decision.
6. When a change to an existing page is necessary, record each file that
   you change. Restore those files when the trial ends. Report any file
   that you cannot restore.

## Check and Deliver

Check the prototype on the surface that the question needs: screenshots
for appearance, observed output or timing for behavior. Give the person
the variants, the evidence, the trade-offs, and a recommendation. Record
the person's decision, the question it settles, and the prototype
location. State that the prototype is temporary. Keep the prototype as
evidence unless the owner asks to remove it. Give the decision to the
next planning or production Task.
