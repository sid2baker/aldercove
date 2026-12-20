# Create a project verification skill

Use this Create branch for a skill that drives a real application and
preserves observable evidence.

## Scope

Identify the primary user interface, start command, required authentication
and data, and the condition that shows the application is ready. Identify
the tools that can drive it and their isolation controls. Follow the active
project's tool rules. Use the documented skill root and name the package
`verify-<app>` when the target library has no required name. If the
application fails to start, repair it only within the assignment.

## Do

State how to start the application, check that it is ready, diagnose a
problem, drive a user path, capture evidence, and clean up. Use stable
selectors, prompts, or other controls.
State required migrations or seed data. Identify the build, process,
test data, and authentication state before checks. Record both visible
and durable effects when both matter.

Map the three to five most important user paths when that many exist.
For each path, state its entry, driving steps, observable passing state,
and prerequisites. Document any included helper's invocation.

## Check

Run one mapped path from start to cleanup. Preserve the observed result
and confirm that it is available after cleanup. Stop only processes the
run started. Remove temporary state. Apply cleanup after a failed run as
well.

If the target could not run or you used a substitute environment, state
which checks still need evidence from the target.
