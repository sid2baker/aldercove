defmodule Workspace.Repo.Migrations.AddAccessManagement do
  use Ecto.Migration

  def change do
    # Keep the existing unique owner index, IDs, outstanding codes and sessions.
    rename table(:users), :role, to: :kind

    alter table(:users) do
      add :disabled_at, :utc_datetime
      add :version, :integer, null: false, default: 1
    end

    create table(:roles) do
      add :name, :string, null: false
      add :name_key, :string, null: false
      add :description, :text, null: false, default: ""
      add :permissions, {:array, :string}, null: false
      add :version, :integer, null: false, default: 1
      timestamps(type: :utc_datetime)
    end

    create unique_index(:roles, [:name_key])

    create table(:user_roles, primary_key: false) do
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
      add :role_id, references(:roles, on_delete: :restrict), primary_key: true
    end

    create index(:user_roles, [:role_id])

    # IDs intentionally outlive deleted invitations and roles.
    create table(:audit_events) do
      add :actor_id, :integer
      add :action, :string, null: false
      add :subject_id, :integer, null: false
      add :details, :map, null: false
      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:audit_events, [:action, :id])
  end
end
