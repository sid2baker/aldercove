defmodule Aldercove.Brand do
  use Ash.Resource,
    domain: Aldercove.Access,
    data_layer: AshSqlite.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  sqlite do
    table "branding"
    repo Aldercove.Repo
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :binary, allow_nil?: false
    attribute :version, :integer, default: 1, allow_nil?: false
  end

  actions do
    action :set_brand, :string do
      transaction? true

      argument :name, :string,
        allow_nil?: false,
        constraints: [max_length: 80, match: ~r/\A[^\r\n]+\z/]

      argument :version, :integer, allow_nil?: false
      run Aldercove.Identity
    end

    defaults [:read]

    create :initialize do
      accept [:name]

      emit Aldercove.Access.Signals, :organization_renamed,
        fields: [brand_id: :id],
        values: [actor_id: actor(:id)]
    end

    update :rename do
      require_atomic? false
      accept [:name]

      emit Aldercove.Access.Signals, :organization_renamed,
        fields: [brand_id: :id],
        values: [actor_id: actor(:id)]

      change optimistic_lock(:version)
    end
  end

  policies do
    policy action(:set_brand) do
      authorize_if {Aldercove.Allowed, permission: "branding.manage"}
    end

    policy action_type(:read) do
      authorize_if always()
    end
  end
end
