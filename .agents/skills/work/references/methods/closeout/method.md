---
name: closeout
description: "Use when the user asks to end an effort or to propose its closeout. Returns a closeout proposal with evidence gaps, or a verified closeout that records retained items, owners, and open actions."
---

# Closeout

An **effort** is the Tasks of one goal and the temporary resources they
share, such as branches, checkouts, and chats. The Close phase records the
disposition of one Task. Closeout ends an effort.

1. Inventory work, evidence, temporary resources, and obligations. Check
   ownership, active use, and authority for each proposed action. For a
   closeout proposal or a decision gate before cleanup, return the
   inventory and proposed actions.
2. Confirm preservation before removing anything. Check unpublished
   commits, modified or ignored files, and evidence that exists only in a
   temporary location. A clean Git status covers only part of this check.
   Preserve shared resources and record their owners.
3. Use the approved order. When cleanup depends on verified delivery or a
   restart check, wait to clean up until that dependency condition is met.
   Reassess when unrelated changes or active use appear.
4. Record the lessons from the effort by the
   [loop rule](../../loop.md#learn-and-improve) before you remove the
   evidence they need. When the assignment asks what to learn from the
   effort, use [Retrospective](../retrospective/method.md).
5. Perform the authorized cleanup. Archive the coordinating chat last
   when that action is requested and available. Retain the evidence and
   verify the actual state of each required action.

A closeout proposal is ready to deliver when it lists the proposed actions and
evidence gaps. For actual closeout, verify each required action before
reporting the closeout complete. Record retained items, reasons, owners,
and actions that remain open.
