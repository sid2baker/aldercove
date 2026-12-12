defmodule Workspace.Roles.Role do
  @moduledoc "A named set of global permissions. Assignment is independent of account kind."
  use Ecto.Schema
  import Ecto.Changeset
  alias Workspace.{Access, Crypto, Encrypted}

  schema "roles" do
    field :name, Encrypted, context: "roles.name", redact: true
    field :name_key, :binary, redact: true
    # Ecto otherwise encrypts defaults at compile time, before runtime keys exist.
    field :description, Encrypted,
      context: "roles.description",
      default: "",
      skip_default_validation: true,
      redact: true

    field :permissions, Encrypted,
      context: "roles.permissions",
      inner: {:array, :string},
      default: [],
      skip_default_validation: true

    field :member_count, :integer, virtual: true, default: 0
    field :version, :integer, default: 1
    timestamps(type: :utc_datetime)
  end

  def changeset(role, attrs) do
    role
    |> cast(attrs, [:name, :description, :permissions])
    |> update_change(:name, &String.trim(&1 || ""))
    |> update_change(:description, &String.trim(&1 || ""))
    |> update_change(:permissions, &Enum.sort(Enum.uniq(&1 || [])))
    |> validate_required(:name)
    |> validate_permissions()
    |> validate_length(:name, max: 60)
    |> validate_length(:description, max: 300)
    |> prepare_key()
    |> unique_constraint(:name, name: :roles_name_key_index)
  end

  defp validate_permissions(changeset) do
    keys = get_field(changeset, :permissions)

    cond do
      keys == [] -> add_error(changeset, :permissions, "cannot be empty", validation: :required)
      Access.valid_grants?(keys) -> changeset
      true -> add_error(changeset, :permissions, "invalid permission set", validation: :grants)
    end
  end

  defp prepare_key(changeset) do
    case get_change(changeset, :name) do
      nil ->
        changeset

      name ->
        normalized = normalize_name(name)

        if normalized in ~w(admin administrator mitglied member) do
          add_error(changeset, :name_key, "reserved", validation: :exclusion)
        else
          put_change(changeset, :name_key, Crypto.lookup("roles.name", normalized))
        end
    end
  end

  def normalize_name(name), do: name |> String.normalize(:nfc) |> String.downcase()
end
