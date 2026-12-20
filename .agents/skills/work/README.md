# Work skill

Use [SKILL.md](SKILL.md) as the entry point. The
[Task reference](references/task.md) defines the assignment and dependency
graph. The [role reference](references/role.md) explains who decides what.
The [loop](references/loop.md) sets the six phase conditions. The
[registry](references/registry.md) lists Methods by the result they help
produce and supplies the menu for `$work help`.

The package uses the portable skill format. The `SKILL.md` frontmatter
uses only `name`, `description`, `license`, and string `metadata`. All
links are relative. Hosts that load skills from a folder can use the
folder as it is. Users invoke the skill with the host's form, such as
`$work`, `/work`, or a request to use the Work skill. Each built-in Method
has the same frontmatter as a project Method.

Use [Maintain Method](references/methods/maintain-method/method.md) to
create, review, or revise [project
Methods](references/registry.md#project-methods).
Docs uses `docs/` by default. Use the [folder template](references/methods/docs/templates/agents.md#structure)
for new setup. Follow an explicit layout in the request or project instructions.

This draft adapts the Jidoka Labs `jido` skill from the [AgentJido source at
a71868c](https://github.com/agentjido/skills/tree/a71868c975d13e6a92d3dfad802b799eac42ce79/skills/jido)
under [Apache 2.0](LICENSE). The Work rewrite adds the Task graph and makes
the loop common to all work. Each Method has its own entry point. A phase
guide links directly to a Method when a specific case needs it.

Docs, Debug, Idea, Roadmap, Routine, Show Me, Sitrep, Software Plan, and
Technical Writing adapt procedures from the same source. The [upstream
attribution](https://github.com/agentjido/skills/blob/a71868c975d13e6a92d3dfad802b799eac42ce79/docs/reference/attribution.md)
identifies the source contributions. Required notices remain with each
adaptation.

Maintain Skill preserves the third-party notices from the two source Methods.

- Authoring. [Matt
  Pocock](references/methods/maintain-skill/LICENSE-MATT-POCOCK), [Compound
  Engineering](references/methods/maintain-skill/LICENSE-COMPOUND-ENGINEERING),
  and [pstack](references/methods/maintain-skill/LICENSE-PSTACK).
- Maintenance. [Cursor](references/methods/maintain-skill/LICENSE-CURSOR).

The 2026-11-27 Method expansion and the Prototype, Optimize, Review
Response, Pause and Resume, Risk Review, Retrospective, Sharpen, Drive, and
Interview Methods restate practices from these sources in Work terms. It
copies no source text. Each Method folder keeps the license of each source
it uses. The [lesson forms](references/loop.md#learn-and-improve) keep their
licenses in `references/`.

| Source | Revision | License | Used by |
| --- | --- | --- | --- |
| [Superpowers](https://github.com/obra/superpowers/tree/22f0b46) | `22f0b46` | MIT | Debug, Verify, Production, Software Plan, Lead, Maintain Skill, Review Response |
| [Matt Pocock skills](https://github.com/mattpocock/skills/tree/4ae2317) | `4ae2317` | MIT | Debug, Verify, Production, Idea, Software Plan, Prototype, Retrospective, Interview, loop |
| [Addy Osmani agent skills](https://github.com/addyosmani/agent-skills/tree/301b02b) | `301b02b` | MIT | Debug, Verify, Production, Research, Understand, Idea, Software Plan, Shape, Ship, Docs |
| [Compound Engineering](https://github.com/EveryInc/compound-engineering-plugin/tree/406b85c4) | `406b85c4` | MIT | Debug, Verify, Production, Lead, Maintain Skill, Prototype, Optimize, Review Response, Pause and Resume, Retrospective, Drive, loop |
| pstack, by Lauren Tan | `7f2d936` | MIT | Debug, Verify, Production, Understand, Software Plan, Lead, Prototype, Optimize, Pause and Resume, Risk Review, Retrospective, Sharpen, Drive, loop |
| [ECC by affaan-m](https://github.com/affaan-m/ECC/tree/b38be6a7) | `b38be6a7` | MIT | Debug, Verify, Production, Research, Idea, Software Plan, Lead, Drive |
| [Cursor plugins](https://github.com/cursor/plugins/tree/6ea7458) | `6ea7458` | MIT | Verify, Ship |
| [gstack](https://github.com/garrytan/gstack/tree/913aca6ac) | `913aca6ac` | MIT | Debug, Verify, Production, Research, Idea, Software Plan, Shape, Ship, Docs, Risk Review, Retrospective, Interview, loop |
| [tstack](https://github.com/t3dotgg/tstack/tree/11e37a7) | `11e37a7` | MIT | Ship |
| [Scientific agent skills](https://github.com/K-Dense-AI/scientific-agent-skills/tree/a25cf9ec) | `a25cf9ec` | MIT | Verify, Research, Idea, Technical Writing, Roadmap, Risk Review |
| [Impeccable](https://github.com/pbakaus/impeccable/tree/9fadc4172) | `9fadc4172` | Apache-2.0 | Verify, Show Me |
| [Anthropic skills](https://github.com/anthropics/skills/tree/ca45fc4) | `ca45fc4` | Apache-2.0 | Maintain Skill |
| [Move 37, by Dan McAteer](https://github.com/DannyMac180/skills/blob/6e6ffc686d7e9d5a181fba61ef7c13af294627ca/move-37/SKILL.md) | `6e6ffc6` | [MIT](references/methods/reframe/LICENSE-MOVE-37) | Reframe |
