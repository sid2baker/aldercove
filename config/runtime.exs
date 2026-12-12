import Config

# Compose injects runtime settings. Development also reads unquoted entries from .env.
setting = fn key ->
  System.get_env(key) ||
    if config_env() == :dev and File.regular?(".env") do
      File.stream!(".env")
      |> Enum.find_value(fn line ->
        case String.split(line, "=", parts: 2) do
          [^key, value] -> String.trim(value)
          _ -> nil
        end
      end)
    end
end

if config_env() != :test do
  config :workspace, :preset, setting.("APP_PRESET")
end

encoded =
  case config_env() do
    :test ->
      # Only the disposable test database uses this deterministic fixture.
      :crypto.hash(:sha256, "workspace/test-fixtures") |> Base.encode64()

    _ ->
      setting.("DATA_ENCRYPTION_KEY")
  end

case Base.decode64(encoded || "") do
  {:ok, <<master::binary-size(32)>>} ->
    # Frozen bytes of the v1 encryption format. Changing them invalidates all
    # existing ciphertext and lookup indexes, regardless of the app name.
    prefix = "waesterpraxis/"

    config :workspace,
      field_prefix: prefix,
      field_key: :crypto.mac(:hmac, :sha256, master, prefix <> "v1/fields"),
      lookup_key: :crypto.mac(:hmac, :sha256, master, prefix <> "v1/lookups")

  _ ->
    raise "DATA_ENCRYPTION_KEY must be 32 random bytes encoded as Base64"
end

# The release CLI runs without a started Phoenix endpoint.
public_url = System.get_env("APP_URL", "http://localhost:4000") |> URI.new!()

unless public_url.scheme in ["http", "https"] and public_url.host not in [nil, ""] and
         public_url.path in [nil, "/"] and is_nil(public_url.userinfo) and
         is_nil(public_url.query) and is_nil(public_url.fragment) do
  raise "APP_URL must be an HTTP(S) origin without a path"
end

config :workspace, :public_url, public_url

if config_env() == :prod do
  # APP_URL describes the browser-facing origin. TLS terminates at the reverse proxy.
  bind = System.get_env("BIND_ADDRESS", "127.0.0.1")

  if public_url.scheme == "http" and
       (public_url.host not in ["localhost", "127.0.0.1", "::1"] or
          bind not in ["127.0.0.1", "::1"]) do
    raise "Use an HTTPS APP_URL and a TLS reverse proxy for network access"
  end

  data_dir = System.get_env("DATA_DIR", "/data")

  config :workspace, Workspace.Repo,
    database: Path.join(data_dir, "workspace.db"),
    pool_size: 4

  origins =
    if public_url.host in ["localhost", "127.0.0.1", "::1"] do
      for host <- ["localhost", "127.0.0.1", "::1"],
          do: URI.to_string(%{public_url | host: host, path: nil})
    else
      [URI.to_string(%{public_url | path: nil})]
    end

  config :workspace, WorkspaceWeb.Endpoint,
    check_origin: origins,
    server: true,
    url: [scheme: public_url.scheme, host: public_url.host, port: public_url.port],
    http: [ip: {0, 0, 0, 0}, port: 4000],
    secret_key_base: File.read!(Path.join(data_dir, "secret_key_base")) |> String.trim()
else
  config :workspace, WorkspaceWeb.Endpoint,
    secret_key_base: Base.encode64(:crypto.strong_rand_bytes(64))
end
