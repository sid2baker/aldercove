defmodule Aldercove.Session do
  use Ash.Resource,
    domain: Aldercove.Access,
    data_layer: AshSqlite.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  sqlite do
    table "sessions"
    repo Aldercove.Repo
  end

  attributes do
    uuid_primary_key :id
    attribute :digest, :binary, allow_nil?: false, sensitive?: true
  end

  relationships do
    belongs_to :account, Aldercove.Account, allow_nil?: false
  end

  actions do
    defaults [:read]

    create :sign_in do
      accept [:digest, :account_id]
    end

    destroy :sign_out
  end

  policies do
    policy always() do
      forbid_if always()
    end
  end
end
