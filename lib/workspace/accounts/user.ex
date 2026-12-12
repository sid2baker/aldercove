defmodule Workspace.Accounts.User do
  @moduledoc "An invited or active account. Only the reserved admin starts without an email."
  use Ecto.Schema
  alias Workspace.{Crypto, Encrypted}
  @type t :: %__MODULE__{}

  schema "users" do
    # The original "admin" row is reserved for setup and local recovery.
    field :kind, Ecto.Enum,
      values: [owner: "admin", admin: "delegated_admin", member: "user"],
      default: :member

    field :disabled_at, :utc_datetime
    field :version, :integer, default: 1
    field :has_avatar, :boolean, virtual: true, default: false
    many_to_many :roles, Workspace.Roles.Role, join_through: "user_roles"
    field :email, Encrypted, context: "users.email", redact: true
    field :email_lookup, :binary, redact: true
    field :password_hash, Encrypted, context: "users.password_hash", redact: true
    field :code_hash, :binary, redact: true
    field :code_expires_at, :utc_datetime
    timestamps(type: :utc_datetime)
  end

  def active?(%__MODULE__{password_hash: hash, disabled_at: nil}), do: is_binary(hash)
  def active?(%__MODULE__{}), do: false

  def status(%__MODULE__{disabled_at: disabled}, _) when not is_nil(disabled), do: :disabled
  def status(%__MODULE__{password_hash: hash}, _) when is_binary(hash), do: :active

  def status(%__MODULE__{code_expires_at: expiry}, now) do
    if expiry && DateTime.after?(expiry, now), do: :pending, else: :expired
  end

  def normalize_email(email) when is_binary(email),
    do: email |> String.trim() |> String.downcase()

  def normalize_email(_), do: ""

  def email_lookup(email), do: Crypto.lookup("users.email", normalize_email(email))

  def valid_email?(email) do
    byte_size(email) <= 254 and String.valid?(email) and
      not String.match?(email, ~r/\p{Cc}/u) and
      String.match?(email, ~r/^[^\s@,;]+@[^\s@,;]+\.[^\s@,;]+$/u)
  end
end
