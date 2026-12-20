# Staged rollout

**Status** — Proposed thresholds until the owner accepts them.

Use this guide when the Work Contract grants a release to users in
stages. Each stage is a separate external action that needs its grant.

1. Deploy to a test environment. Run the full required checks and a short
   manual check of the critical paths.
2. Deploy to production with the new behavior off. Check the health check
   and the error monitor.
3. Turn the behavior on for internal users. Watch it for the agreed
   period.
4. Turn it on for a small share of users. Compare their results with the
   baseline. Go to the next stage only when each threshold passes.
5. Increase the share in steps. Keep the ability to go back one step at
   each point.
6. After the full release, remove the switch and the old code path.

| Measure | Continue | Hold and investigate | Roll back |
| --- | --- | --- | --- |
| Error rate | Within 10 percent of baseline | 10 to 100 percent above baseline | More than 2 times baseline |
| 95th percentile latency | Within 20 percent of baseline | 20 to 50 percent above baseline | More than 50 percent above baseline |
| Client errors | No new types | New types in less than 0.1 percent of sessions | New types in more than 0.1 percent of sessions |
| Business measure | Same or better | Less than 5 percent worse | More than 5 percent worse |

Roll back at once for a data integrity problem, a security
vulnerability, or a sudden increase in user reports.

Give each behavior switch an owner and a removal date. Do not put one
switch inside another. Check both states of each switch.
