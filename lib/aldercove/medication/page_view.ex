defmodule Aldercove.Medication.PageView do
  @moduledoc "Reusable page settings, independent of review decisions and case versions."
  use Ash.Resource,
    domain: Aldercove.Medication,
    data_layer: AshSqlite.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Aldercove.Scanning.Adjustment
  alias Aldercove.Secrets

  sqlite do
    table "medication_page_views"
    repo Aldercove.Repo

    references do
      reference :plan, on_delete: :delete
    end
  end

  relationships do
    belongs_to :plan, Aldercove.Medication.Plan, primary_key?: true, allow_nil?: false
  end

  attributes do
    attribute :page, :integer,
      primary_key?: true,
      allow_nil?: false,
      constraints: [min: 1, max: 10_000]

    attribute :settings, :binary, sensitive?: true, allow_nil?: false
  end

  actions do
    defaults [:read]

    read :for_plan do
      argument :plan_id, :uuid, allow_nil?: false
      filter expr(plan_id == ^arg(:plan_id))
    end

    create :remember do
      accept [:plan_id, :page]
      argument :view, :map, allow_nil?: false
      upsert? true
      upsert_fields [:settings]

      change fn cs, _ ->
               view = cs.arguments.view

               if Adjustment.valid?(view) do
                 Ash.Changeset.force_change_attribute(
                   cs,
                   :settings,
                   Secrets.seal(Jason.encode!(view), "page-view")
                 )
               else
                 Ash.Changeset.add_error(cs, field: :view, message: "invalid page settings")
               end
             end,
             only_when_valid?: true
    end
  end

  policies do
    policy always() do
      authorize_if {Aldercove.Allowed, permission: "medication.review"}
    end
  end

  def load(id, token) do
    views = Aldercove.Medication.page_views!(id, actor: token)

    Map.new(views, fn entry ->
      {entry.page, entry.settings |> Secrets.open("page-view") |> Jason.decode!()}
    end)
  end
end
