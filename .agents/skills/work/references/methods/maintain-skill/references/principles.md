# Authoring principles

## Describe the result first

Name the result, its recipient, and the acceptance criteria. State what
evidence makes the result ready to deliver. When the skill records closure,
identify who can accept the result or otherwise close the Task. State the
condition that selects each branch.

## Put each rule where it applies

- State the required fields, order, dependency conditions, decision gates,
  checks, limits, and handoffs.
- Leave valid approaches to the assignee's judgment. Require an exact command
  or order when variation can break a required condition.
- Give each failure its next authorized action. Preserve stop conditions,
  progress reviews, and decision gates. Refer to the loop when its
  rules already apply.
- Put branch details behind a link at the point of selection. Keep only
  detail that changes behavior, prevents a known failure, or supplies a
  necessary fact.
- Match the form of the text to the failure. When the agent breaks a rule
  under pressure, state the rule, the excuses it must refuse, and the
  warning signs. When the output has the wrong shape, give the correct
  form as steps. When the output omits a required element, add a required
  field to the template.
- Give each step a completion condition that is checkable and demanding.
- Delete instructions that the agent follows without them. Do not copy
  facts that the environment supplies.
- Describe portable behavior. Put a host-specific step in a reference that
  the skill links only for that host, and state what other hosts do.

## Identify responsibility

Name the [roles](../../../role.md#who-decides-what) that affect the result.
Give each delegated Task a Work Contract. State which decisions must be made
before work can continue and who can make them.

## Check the changed behavior

Check the package mechanically. For changed routing, use one matching case,
one nearby case that should select another route, and an explicit invocation.
For changed continuation, exercise a recoverable failure, a repeat that
needs a new approach, and a real stop. For a material change, check that the
next recipient can use the result.

Use a supported environment that can expose the failure. Isolate side
effects and keep actual permission limits in force. State what ran and
which required checks still need evidence.
