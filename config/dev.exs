import Config

config :workspace, Workspace.Repo, database: Path.expand("../workspace_dev.db", __DIR__)

config :workspace, WorkspaceWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4000],
  check_origin: ["http://localhost:4000", "http://127.0.0.1:4000"],
  code_reloader: true,
  debug_errors: true,
  live_reload: [
    patterns: [
      ~r"priv/static/.*\.(js|css)$",
      ~r"lib/workspace_web/.*\.(ex|heex)$"
    ]
  ]

config :phoenix, :plug_init_mode, :runtime
