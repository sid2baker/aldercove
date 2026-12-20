defmodule Aldercove.Event do
  use Ash.Resource,
    domain: Aldercove.Access,
    extensions: [MishkaGervaz.Resource],
    data_layer: AshSqlite.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Web.TableCells

  mishka_gervaz do
    table do
      identity do
        name :activity
        route("/workspace/settings/activity")
      end

      columns do
        default_sort occurred_at: :desc, id: :desc

        column :occurred_at do
          label(fn -> gettext("Time") end)
          sortable(true)
        end

        column :operation do
          label(fn -> gettext("Action") end)
          sortable(true)
          render(&TableCells.label/1)
        end

        column :actor_id do
          label(fn -> gettext("Actor") end)
          format(fn _, event, _ -> event end)
          render(&TableCells.actor/1)
        end

        column :subject_id do
          label(fn -> gettext("Subject") end)
          format(fn _, event, _ -> event end)
          render(&TableCells.subject/1)
        end
      end
    end
  end

  sqlite do
    table "events"
    repo Aldercove.Repo
  end

  attributes do
    uuid_primary_key :id
    attribute :actor_id, :uuid
    attribute :subject_id, :uuid, allow_nil?: false
    attribute :operation, :atom, allow_nil?: false
    create_timestamp :occurred_at
  end

  calculations do
    calculate :labels, :map, Aldercove.EventLabels,
      load: [:operation, :actor_id, :subject_id],
      sensitive?: true
  end

  signals_in do
    from Aldercove.Access.Signals do
      on :account_changed, :record, inputs: [:actor_id, :operation, subject_id: :account_id]
      on :role_defined, :record_role, inputs: [:actor_id, subject_id: :role_id]
      on :organization_renamed, :record_brand, inputs: [:actor_id, subject_id: :brand_id]
    end

    from Aldercove.Medication.Signals do
      on :case_deleted, :record_case_deleted, inputs: [subject_id: :plan_id]
      on :plan_changed, :record_plan, inputs: [subject_id: :plan_id]
      on :plan_assigned, :record_assignment, inputs: [subject_id: :plan_id]
    end

    from Aldercove.Scanning.Signals do
      on :scan_deleted, :record_scan_deleted, inputs: [subject_id: :document_id]
      on :document_received, :record_upload, inputs: [subject_id: :document_id]
      on :review_saved, :record_review, inputs: [subject_id: :document_id]
    end
  end

  actions do
    defaults [:read]

    read :browse do
      prepare build(load: [:labels])
      pagination offset?: true, countable: true, required?: true, default_limit: 20
    end

    create :record do
      accept [:actor_id, :subject_id, :operation]
    end

    create :record_role do
      accept [:actor_id, :subject_id]
      change set_attribute(:operation, :define_role)
    end

    create :record_brand do
      accept [:actor_id, :subject_id]
      change set_attribute(:operation, :rename)
    end

    create :record_scan_deleted do
      accept [:subject_id]
      change set_attribute(:operation, :scan_deleted)
    end

    create :record_case_deleted do
      accept [:subject_id]
      change set_attribute(:operation, :case_deleted)
    end

    create :record_plan do
      accept [:subject_id]
      change set_attribute(:operation, :plan_changed)
    end

    create :record_assignment do
      accept [:subject_id]
      change set_attribute(:operation, :plan_assigned)
    end

    create :record_upload do
      accept [:subject_id]
      change set_attribute(:operation, :document_received)
    end

    create :record_review do
      accept [:subject_id]
      change set_attribute(:operation, :review_saved)
    end
  end

  changes do
    change fn changeset, context ->
             case context.actor do
               {:scanner, _} ->
                 changeset

               token ->
                 case Aldercove.Identity.current(token) do
                   {:ok, actor} ->
                     Ash.Changeset.force_change_attribute(changeset, :actor_id, actor.id)

                   _ ->
                     Ash.Changeset.add_error(changeset,
                       field: :actor_id,
                       message: "invalid actor"
                     )
                 end
             end
           end,
           where: [
             action_is([
               :record_scan_deleted,
               :record_case_deleted,
               :record_upload,
               :record_review,
               :record_plan,
               :record_assignment
             ])
           ]
  end

  policies do
    policy action(:record_scan_deleted) do
      authorize_if signal_in(Aldercove.Scanning.Signals, :scan_deleted)
    end

    policy action(:record_case_deleted) do
      authorize_if signal_in(Aldercove.Medication.Signals, :case_deleted)
    end

    policy action(:record_plan) do
      authorize_if signal_in(Aldercove.Medication.Signals, :plan_changed)
    end

    policy action(:record_assignment) do
      authorize_if signal_in(Aldercove.Medication.Signals, :plan_assigned)
    end

    policy action(:record_upload) do
      authorize_if signal_in(Aldercove.Scanning.Signals, :document_received)
    end

    policy action(:record_review) do
      authorize_if signal_in(Aldercove.Scanning.Signals, :review_saved)
    end

    policy action_type(:read) do
      authorize_if {Aldercove.Allowed, permission: "audit.view"}
    end
  end
end
