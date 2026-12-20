ExUnit.start()
Ecto.Migrator.run(Aldercove.Repo, :up, all: true, log: false)
