import Config

if config_env() != :test do
  secret = fn name ->
    if config_env() == :dev do
      System.get_env(name) || File.read!(Path.expand("../data/#{name}", __DIR__)) |> String.trim()
    else
      System.fetch_env!(name)
    end
  end

  <<key::binary-size(32)>> = secret.("DATA_ENCRYPTION_KEY") |> Base.decode64!()
  config :aldercove, key: key
  config :aldercove, Aldercove.Web.Endpoint, secret_key_base: secret.("SECRET_KEY_BASE")

  config :aldercove,
         :medication_model,
         System.get_env("ALDERCOVE_MEDICATION_MODEL") ||
           Path.expand("../data/medication.gguf", __DIR__)

  path = Path.expand("../data/PUBLIC_ORIGIN", __DIR__)
  origin = System.get_env("PUBLIC_ORIGIN") || if(File.regular?(path), do: File.read!(path))

  if origin do
    config :aldercove, Aldercove.Web.Endpoint,
      check_origin: ["http://localhost:4000", "http://127.0.0.1:4000", String.trim(origin)]
  end
end

config :aldercove, scanner_token: System.get_env("SCANNER_TOKEN")

config :aldercove, :ocr_language, System.get_env("OCR_LANGUAGE")
