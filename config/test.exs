import Config

config :workspace, Workspace.Repo,
  database: Path.expand("../workspace_test.db", __DIR__),
  pool: Ecto.Adapters.SQL.Sandbox

config :workspace, WorkspaceWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  server: false

config :logger, level: :info
config :phoenix, :plug_init_mode, :runtime
config :phoenix_live_view, enable_expensive_runtime_checks: true
config :argon2_elixir, t_cost: 1, m_cost: 8, parallelism: 1
