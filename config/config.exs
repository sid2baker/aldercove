import Config

config :workspace,
  ecto_repos: [Workspace.Repo],
  generators: [timestamp_type: :utc_datetime]

config :workspace, Workspace.Repo,
  journal_mode: :wal,
  secure_delete: :on,
  default_transaction_mode: :immediate,
  busy_timeout: 5_000,
  log: false

config :workspace, WorkspaceWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: WorkspaceWeb.ErrorHTML, json: WorkspaceWeb.ErrorJSON],
    layout: false
  ],
  live_view: [signing_salt: "wP9sLr7h"],
  pubsub_server: Workspace.PubSub

config :phoenix, :json_library, Jason
# Log only matched routes and explicit account events, including in development.
config :phoenix, :filter_parameters, {:keep, []}
config :phoenix, :logger, false

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [
    :request_id,
    :event,
    :actor_id,
    :subject_id,
    :audit_id,
    :user_id,
    :permission,
    :method,
    :route,
    :status,
    :duration_ms
  ]

import_config "#{config_env()}.exs"
