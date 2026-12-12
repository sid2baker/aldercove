import Config

config :logger, level: :info

config :logger, :default_handler,
  formatter:
    {LoggerJSON.Formatters.Basic,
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
     ]}
