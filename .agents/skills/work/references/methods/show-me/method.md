---
name: show-me
description: "Use when a visual can explain a relationship, sequence, or structure. Returns the smallest accurate visual that answers the reader's question."
---

# Show Me

Use this Method when a visual answers the question better than text. Use
[Understand](../understand/method.md) when the reader needs a text
account.

## Scope and Do

1. Identify the reader, question, and facts that need to be visible.
   Check current sources and mark assumptions or proposed relationships.
2. Choose a form suited to the question. Use a tree for ownership or
   structure, a flow or sequence diagram for actions and handoffs,
   pseudocode for logic, and a small diff for a proposed change. Use a
   plot for measured data. Use a local artifact when it needs space,
   interaction, or reuse.
3. Show one main idea per view. Use the project's names. Label what a
   line, arrow, state, or number means when the meaning is unclear.
   Add only the brief text needed to read the visual.

## Check and Deliver

Check that the visual answers the question. Compare its labels, links,
direction, and values with the evidence. Make your own judgment before
you read the output of automated checks. Ask whether the visual could
describe an unrelated system without change. If it could, it is too
generic. Count the choices at each point where the reader must decide.
Eight or more choices is too many for one view. Correct unsupported elements
or mark the evidence gap. If the result is a file, confirm that it exists
and check readability at its intended size with an available preview.
Give the reader the visual and identify any material evidence or preview
limit.
