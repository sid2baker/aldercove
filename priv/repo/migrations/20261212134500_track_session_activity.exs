defmodule Workspace.Repo.Migrations.TrackSessionActivity do
  use Ecto.Migration

  def change do
    alter table(:sessions) do
      add :last_seen_at, :utc_datetime
    end

    # Start the idle window now without extending existing absolute deadlines.
    execute "UPDATE sessions SET last_seen_at = CURRENT_TIMESTAMP", "SELECT 1"
  end
end
