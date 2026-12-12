defmodule Workspace.Repo.Migrations.CreateAccounts do
  use Ecto.Migration

  def change do
    create table(:users) do
      add :email, :string, collation: "NOCASE"
      add :role, :string, null: false, default: "user"
      add :password_hash, :string
      add :code_hash, :binary
      add :code_expires_at, :utc_datetime
      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:email])
    create unique_index(:users, [:role], where: "role = 'admin'")

    # Reserve the sole admin account before accepting any HTTP traffic.
    execute """
            INSERT INTO users (role, inserted_at, updated_at)
            VALUES ('admin', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
            """,
            "DELETE FROM users WHERE role = 'admin'"

    create table(:sessions, primary_key: false) do
      add :token_hash, :binary, primary_key: true, null: false
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :expires_at, :utc_datetime, null: false
    end

    create index(:sessions, [:user_id])
    create index(:sessions, [:expires_at])
  end
end
