defmodule Aldercove.Repo.Migrations.PersistentSessions do
  @moduledoc "Keep active sessions without reviving previously expired tokens."
  use Ecto.Migration

  def up do
    execute("DELETE FROM sessions WHERE expires <= unixepoch() OR seen <= unixepoch() - 900")

    alter table(:sessions) do
      remove(:seen)
      remove(:expires)
    end
  end

  def down do
    # Persistent sessions have no trustworthy last activity time.
    execute("DELETE FROM sessions")

    alter table(:sessions) do
      add(:expires, :bigint, null: false)
      add(:seen, :bigint, null: false)
    end
  end
end
