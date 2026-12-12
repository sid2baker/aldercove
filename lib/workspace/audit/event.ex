defmodule Workspace.Audit.Event do
  @moduledoc false
  use Ecto.Schema

  schema "audit_events" do
    field :actor_id, :integer
    field :action, :string
    field :subject_id, :integer

    field :details, Workspace.Encrypted,
      context: "audit_events.details",
      inner: :map,
      redact: true

    timestamps(type: :utc_datetime, updated_at: false)
  end
end
