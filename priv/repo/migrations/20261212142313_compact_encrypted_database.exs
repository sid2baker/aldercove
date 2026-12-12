defmodule Workspace.Repo.Migrations.CompactEncryptedDatabase do
  use Ecto.Migration

  # VACUUM cannot run inside the encryption transaction. Rebuild once to
  # discard old free pages, then truncate the pre-migration WAL.
  @disable_ddl_transaction true

  def up do
    repo().query!("VACUUM")

    case repo().query!("PRAGMA wal_checkpoint(TRUNCATE)").rows do
      [[0, _, _]] -> :ok
      _ -> raise "Could not truncate the SQLite WAL. Close other database connections and retry."
    end
  end
end
