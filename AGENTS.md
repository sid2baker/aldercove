# Aldercove

Use the repository's [Elixir](.agents/skills/elixir/SKILL.md), [Phoenix](.agents/skills/phoenix/SKILL.md),
[Ecto](.agents/skills/ecto/SKILL.md) and [OTP](.agents/skills/otp/SKILL.md) skills as relevant.
They come from [elixir-agent-tools](https://github.com/georgeguimaraes/elixir-agent-tools/tree/ac3a5a1661a087158b39d5eb742b3c25fe3c7b44/plugins/elixir-dev/skills)
under its [Apache 2.0 license](.agents/skills/LICENSE). Keep them local to this project.

For UI work, use the project-local [UI SDK](.agents/skills/ui-sdk/SKILL.md)
for Web Component behavior and [shadcn](.agents/skills/shadcn/SKILL.md)
as a design reference. Keep Phoenix LiveView and HEEx as the application layer.
Serve assets locally. These skills are development references only.

- [UI SDK source](https://github.com/vercel-labs/ui/tree/123792385d262fed6243714fc47d47025ed40097/packages/core/skills/ui-sdk) ([Apache 2.0](.agents/skills/ui-sdk/LICENSE))
- [shadcn source](https://github.com/shadcn-ui/ui/tree/c666d3cf934de461faf5ebfb24717cf06ab3bbd5/skills/shadcn) ([MIT](.agents/skills/shadcn/LICENSE.md))

## Project conventions

- Use German UI text, English code and documentation. Reuse shared HEEx components and CSS tokens.
- Keep sign-in, sign-out and password flows in controllers. Use the authenticated LiveView session for modules.
- Declare permissions in Access. Check them at the route, during live interaction and in the domain context. Treat socket state as a snapshot.
- Keep SQLite transactions short. Publish invalidations after commits and re-read data through authorized contexts.
- Keep credentials, emails, free text and other personal data out of logs, URLs and persistent browser storage.
- Use Conventional Commits with an English subject, e.g. `fix(roles): refresh permissions after assignment`.
- Set `MIX_HOME="$PWD/.mix"`. Run focused tests first, then `mix precommit`. Prefix agent Mix commands with `unbuffer` from Expect. Refresh framework links with `mix usage_rules.sync` after dependency changes.

<!-- usage-rules-start -->
<!-- phoenix:ecto-start -->
## phoenix:ecto usage
[phoenix:ecto usage rules](deps/phoenix/usage-rules/ecto.md)
<!-- phoenix:ecto-end -->
<!-- phoenix:elixir-start -->
## phoenix:elixir usage
[phoenix:elixir usage rules](deps/phoenix/usage-rules/elixir.md)
<!-- phoenix:elixir-end -->
<!-- phoenix:html-start -->
## phoenix:html usage
[phoenix:html usage rules](deps/phoenix/usage-rules/html.md)
<!-- phoenix:html-end -->
<!-- phoenix:liveview-start -->
## phoenix:liveview usage
[phoenix:liveview usage rules](deps/phoenix/usage-rules/liveview.md)
<!-- phoenix:liveview-end -->
<!-- phoenix:phoenix-start -->
## phoenix:phoenix usage
[phoenix:phoenix usage rules](deps/phoenix/usage-rules/phoenix.md)
<!-- phoenix:phoenix-end -->
<!-- usage-rules-end -->
