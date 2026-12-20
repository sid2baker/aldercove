import Config
config :ash_jido, :actor_resolver, Aldercove.AgentActor
config :ash, :default_string_length_count, :codepoints

config :aldercove,
  ash_domains: [Aldercove.Access, Aldercove.Scanning, Aldercove.Medication],
  ecto_repos: [Aldercove.Repo]

config :aldercove, Aldercove.Repo,
  database: Path.expand("../data/workspace.db", __DIR__),
  pool_size: 1,
  default_transaction_mode: :immediate,
  log: false

config :ash_jido, :actor_resolver, Aldercove.AgentActor
config :ash, :include_embedded_source_by_default?, false

if config_env() == :test do
  config :aldercove, Aldercove.Repo, database: ":memory:", journal_mode: :memory

  config :aldercove,
         :medication_words,
         Path.join(System.tmp_dir!(), "ald-words-#{System.pid()}.txt")

  config :aldercove, key: :crypto.strong_rand_bytes(32)
end

config :phoenix, :json_library, Jason
config :phoenix, :filter_parameters, {:keep, []}

config :aldercove, Aldercove.Web.Endpoint,
  adapter: Bandit.PhoenixAdapter,
  url: [host: "localhost"],
  http: [ip: {127, 0, 0, 1}, port: 4000],
  pubsub_server: Aldercove.PubSub,
  live_view: [signing_salt: "aldercove-live"],
  render_errors: [
    formats: [html: Aldercove.Web.ErrorHTML, json: Aldercove.Web.ErrorJSON],
    layout: false,
    log: false
  ]

if config_env() == :test do
  config :aldercove, Aldercove.Web.Endpoint,
    secret_key_base: Base.encode64(:crypto.strong_rand_bytes(64))
end

config :mishka_gervaz, :gettext_backend, Aldercove.Web.Gettext
