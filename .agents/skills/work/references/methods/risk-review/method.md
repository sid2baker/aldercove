---
name: risk-review
description: "Use when a plan, decision, or change needs its risks found before someone commits to it. Returns the risks with their triggers, effects, controls, owners, and review triggers, the cleared risks, and the residual risk for the owner to accept."
---

# Risk Review

**Status** — Proposed Method until the owner accepts it.

Use [Idea](../idea/method.md) when the outcome itself is in question,
[Research](../research/method.md) to choose among options, and
[Verify](../verify/method.md) to check a candidate against its criteria.

## Scope

Identify the plan, decision, or change, the commitment that follows, and
its owner. Identify what the owner can tolerate and who accepts the
residual risk. Acceptance of residual risk is a reserved decision.

## Do

1. State the strongest form of the plan before you look for risks.
2. Run a premortem. Assume that the plan failed or caused harm. List the
   causes across people, process, information, tools, dependencies, cost,
   time, law, security, and misuse.
3. Find two mechanisms that would show the same early success. Turn each
   one into a check that can tell them apart.
4. Record each risk in the same form:

```text
Risk:        what goes wrong
Trigger:     the condition or event that starts it
Effect:      who or what it affects, and how much
Likelihood:  high, medium, low, or unknown, with the reason
Detection:   how and when someone sees it, or "not visible"
Control:     what prevents it or limits it now
Response:    the proposed change, check, or recovery
Owner:       the person responsible for the response
Review:      the threshold or event that starts a new review
Status:      open, mitigated, or cleared; accepted only after the owner
             decides, with a pointer to that decision
```

5. Treat a risk with no check, no control, and no visible signal as
   critical. Treat an effect that cannot be reversed and has no recovery
   plan as a blocker.
6. Keep cleared risks in a separate list with what you checked. A search
   that found nothing is a result.
7. Name the one assumption that, if wrong, changes the decision to
   proceed.

## Check

Check that each risk has a response, an owner, and a status. Do not
leave a risk without a response. Check that each likelihood and
effect has its evidence or is marked unknown. Check that each blocker and
each critical risk is in the summary.

## Deliver

Give the owner the risks in order of severity: blockers first, then critical
risks, then the others by effect and then likelihood. Include the cleared
risks, the key assumption, and a proposed disposition: proceed, revise,
pause, stop, or get an outside review. The owner decides whether to accept
the residual risk and whether to commit.
