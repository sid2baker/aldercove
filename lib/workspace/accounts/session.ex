defmodule Workspace.Accounts.Session do
  @moduledoc false
  use Ecto.Schema

  @idle_seconds 15 * 60

  def idle_seconds, do: @idle_seconds

  @primary_key {:token_hash, :binary, redact: true}
  schema "sessions" do
    belongs_to :user, Workspace.Accounts.User
    field :last_seen_at, :utc_datetime
    field :expires_at, :utc_datetime
  end
end
