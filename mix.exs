defmodule Aldercove.MixProject do
  use Mix.Project

  def project do
    [
      app: :aldercove,
      version: "0.1.0",
      compilers: [:ash_signals] ++ Mix.compilers(),
      aliases: [
        setup: [&prepare_local/1, "ecto.migrate", "run priv/setup.exs"]
      ],
      elixir: "~> 1.20",
      deps: [
        {:ash, "~> 3.42.1"},
        {:ash_authentication, "~> 4.15.4"},
        {:argon2_elixir, "~> 4.1"},
        {:jido, github: "agentjido/jido", ref: "b9dd510ab80441d69d712f45911a53413933d601"},
        {:ash_jido,
         github: "agentjido/ash_jido", ref: "0de39b0c4560caea7647e785c753af39065bb082"},
        {:mishka_gervaz, "0.0.15"},
        {:ash_sqlite, "~> 0.3.1"},
        {:image_ocr, "~> 0.3.0"},
        {:vix, "~> 0.45.0"},
        {:gettext, "~> 1.1"},
        {:simple_sat, "~> 0.1.4"},
        {:phoenix_live_view, "~> 1.2.18"},
        {:phoenix, "~> 1.8.19"},
        {:bandit, "~> 1.16"},
        {:lazy_html, "~> 0.1.16", only: :test}
      ]
    ]
  end

  defp prepare_local(_) do
    if Mix.env() != :dev, do: Mix.raise("Run mix setup in development only.")

    if Enum.any?(Mix.Dep.Lock.read(), fn {app, _} -> not File.dir?("deps/#{app}") end) do
      Mix.Task.run("deps.get")
    end

    File.mkdir_p!("data")
    File.chmod!("data", 0o700)

    for {name, bytes} <- [{"DATA_ENCRYPTION_KEY", 32}, {"SECRET_KEY_BASE", 64}],
        is_nil(System.get_env(name)),
        path = Path.join("data", name),
        not File.exists?(path) do
      if File.exists?("data/workspace.db") do
        Mix.raise("Existing database found. Restore #{name} in the environment or #{path}.")
      end

      File.write!(path, Base.encode64(:crypto.strong_rand_bytes(bytes)), [:exclusive])
      File.chmod!(path, 0o600)
    end
  end

  def application, do: [mod: {Aldercove.Application, []}, extra_applications: [:logger, :crypto]]
end
