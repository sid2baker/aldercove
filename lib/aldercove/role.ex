defmodule Aldercove.Role do
  use Ash.Resource,
    domain: Aldercove.Access,
    data_layer: AshSqlite.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  sqlite do
    table "roles"
    repo Aldercove.Repo
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :binary, allow_nil?: false
    attribute :permissions, {:array, :string}, allow_nil?: false
  end

  actions do
    action :define_role, :string do
      transaction? true
      argument :name, :string, allow_nil?: false, constraints: [max_length: 80]
      argument :permissions, {:array, :string}, allow_nil?: false
      run Aldercove.Identity
    end

    defaults [:read]

    create :define do
      accept [:name, :permissions]

      emit Aldercove.Access.Signals, :role_defined,
        fields: [role_id: :id],
        values: [actor_id: actor(:id)]
    end
  end

  policies do
    policy action(:define_role) do
      authorize_if {Aldercove.Allowed, permission: "roles.manage"}
    end

    policy action_type(:read) do
      authorize_if {Aldercove.Allowed, permission: "roles.view"}
    end
  end
end
