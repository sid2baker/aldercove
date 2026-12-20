defmodule Aldercove.Access.Signals do
  use Ash.Signals

  signals do
    signal :account_changed do
      argument :account_id, :uuid, allow_nil?: false
      argument :actor_id, :uuid

      argument :operation, :atom,
        allow_nil?: false,
        constraints: [
          one_of:
            ~w(setup reset invite renew recover activated recovered credentials_changed assign disable enable revoke)a
        ]
    end

    signal :role_defined do
      argument :role_id, :uuid, allow_nil?: false
      argument :actor_id, :uuid, allow_nil?: false
    end

    signal :organization_renamed do
      argument :brand_id, :uuid, allow_nil?: false
      argument :actor_id, :uuid, allow_nil?: false
    end
  end
end

defmodule Aldercove.Scanning.Signals do
  use Ash.Signals

  signals do
    signal :scan_deleted do
      argument :document_id, :uuid, allow_nil?: false
    end

    signal :document_received do
      argument :document_id, :uuid, allow_nil?: false
    end

    signal :review_saved do
      argument :document_id, :uuid, allow_nil?: false
    end
  end
end

defmodule Aldercove.Medication.Signals do
  use Ash.Signals

  signals do
    signal :case_deleted do
      argument :plan_id, :uuid, allow_nil?: false
    end

    signal :plan_changed do
      argument :plan_id, :uuid, allow_nil?: false
    end

    signal :plan_assigned do
      argument :plan_id, :uuid, allow_nil?: false
    end
  end
end
