defmodule Workspace.Repo.Migrations.AddBrandingAndAvatars do
  use Ecto.Migration

  def change do
    create table(:branding) do
      add :name, :string, null: false
      add :logo, :binary
      add :version, :integer, null: false, default: 1
    end

    execute "INSERT INTO branding (id, name) VALUES (1, 'Workspace')", "DELETE FROM branding"

    # Keep image data off the session and user list read paths.
    create table(:avatars, primary_key: false) do
      add :user_id, references(:users, on_delete: :delete_all), primary_key: true
      add :image, :binary, null: false
    end
  end
end
