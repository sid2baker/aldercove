# Exploratory check

Use this guide when the Task asks you to find defects in a running
application with no fixed list of criteria. Keep each finding as
evidence. Use [Production](../../production/method.md) or
[Debug](../../debug/method.md) for repairs.

## For each page or screen

1. Take a screenshot and look for layout defects and missing content.
2. Use each button, link, and control. Check that each one does what it
   says.
3. Fill each form with empty, incorrect, long, and special input. Submit
   a form only when the Work Contract permits writes to that target.
   Otherwise, report the submit as a check that did not run.
4. Check each path in and out: back, deep links, and menus.
5. Check the [states](evidence.md#states-to-check).
6. Read the console and the failed network requests after each action.

## Classify each finding

| Severity | Meaning |
| --- | --- |
| Critical | It blocks a core path, loses data, or stops the application. |
| High | A main function does not work and there is no other way. |
| Medium | It works, but with a clear problem. Another way exists. |
| Low | A small appearance or text problem. |

Give each finding a category: appearance, function, usability, content,
performance, console and network errors, or accessibility.

## Stop rule

When the Task also repairs findings, stop and report after two reverts,
after one change to a file that is not related to the finding, or when
only low findings remain. Check progress after each five repairs.
These are proposed defaults.
