defmodule Workspace.Repo.Migrations.EncryptPersistedFields do
  use Ecto.Migration
  alias Workspace.Crypto

  def up do
    create table(:data_key_check, primary_key: false) do
      add :marker, :binary, null: false
    end

    drop index(:users, [:email])

    alter table(:users) do
      add :email_lookup, :binary
    end

    create unique_index(:users, [:email_lookup])
    flush()

    repo().query!("INSERT INTO data_key_check (marker) VALUES (?)", [seal("key-check", "v1")])

    # Read the original SQLite values directly, including JSON text. The schema
    # loaders already expect encrypted fields and must not run on these rows.
    rewrite(
      "users",
      "id",
      ~w(email password_hash),
      ~w(email password_hash email_lookup),
      &encrypt_user/1
    )

    role_fields = ~w(name name_key description permissions)
    rewrite("roles", "id", role_fields, role_fields, &encrypt_role/1)

    rewrite("branding", "id", ~w(name logo), ~w(name logo), fn [name, logo] ->
      [seal("branding.name", name), seal("branding.logo", logo)]
    end)

    rewrite("avatars", "user_id", ~w(image), ~w(image), fn [image] ->
      [seal("avatars.image", image)]
    end)

    rewrite("audit_events", "id", ~w(details), ~w(details), fn [details] ->
      [seal("audit_events.details", details)]
    end)
  end

  defp encrypt_user([email, hash]) do
    email = if email, do: email |> String.trim() |> String.downcase()

    [
      seal("users.email", email),
      seal("users.password_hash", hash),
      lookup("users.email", email)
    ]
  end

  defp encrypt_role([name, normalized, description, permissions]) do
    [
      seal("roles.name", name),
      lookup("roles.name", normalized),
      seal("roles.description", description),
      seal("roles.permissions", permissions)
    ]
  end

  defp rewrite(table, pk, inputs, outputs, transform) do
    select =
      "SELECT #{pk}, #{Enum.join(inputs, ", ")} FROM #{table} WHERE #{pk} > ? ORDER BY #{pk} LIMIT 32"

    fields = Enum.map_join(outputs, ", ", &"#{&1} = ?")
    update = "UPDATE #{table} SET #{fields} WHERE #{pk} = ?"
    batch(select, update, transform, 0)
  end

  defp batch(select, update, transform, cursor) do
    case repo().query!(select, [cursor]).rows do
      [] ->
        :ok

      rows ->
        last =
          Enum.reduce(rows, cursor, fn [id | values], _ ->
            repo().query!(update, transform.(values) ++ [id])
            id
          end)

        batch(select, update, transform, last)
    end
  end

  defp seal(_, nil), do: nil
  defp seal(context, value), do: {:blob, Crypto.encrypt(context, value)}
  defp lookup(_, nil), do: nil
  defp lookup(context, value), do: {:blob, Crypto.lookup(context, value)}
end
