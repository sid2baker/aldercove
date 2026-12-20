defmodule Aldercove.Account do
  use Ash.Resource,
    domain: Aldercove.Access,
    extensions: [AshAuthentication, MishkaGervaz.Resource],
    data_layer: AshSqlite.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Web.TableCells

  authentication do
    strategies do
      password :password do
        identity_field(:login)
        hashed_password_field(:password_hash)
        hash_provider(Aldercove.Password)
        registration_enabled?(false)
        sign_in_tokens_enabled?(false)
      end
    end
  end

  mishka_gervaz do
    table do
      identity do
        name :accounts
        route("/workspace/settings/accounts")
      end

      columns do
        default_sort kind: :asc, id: :asc

        column :email do
          label(fn -> gettext("Email") end)
          render(&TableCells.email/1)
        end

        column :kind do
          label(fn -> gettext("Base role") end)
          sortable(true)
          render(&TableCells.label/1)
        end

        column :state do
          label(fn -> gettext("Status") end)
          sortable(true)
          render(&TableCells.label/1)
        end
      end

      row_actions do
        action :renew do
          type :event
          event "renew"

          visible fn user, state ->
            user.state == :pending and TableCells.can_manage?(user, state, "users.invite")
          end

          confirm fn _ -> gettext("Renew this invitation and invalidate the previous code?") end

          ui do
            label(fn -> gettext("Renew") end)
          end
        end

        action :revoke_invitation do
          type :event
          event "revoke_invitation"

          visible fn user, state ->
            user.state == :pending and TableCells.can_manage?(user, state, "users.revoke")
          end

          confirm fn _ -> gettext("Revoke this invitation?") end

          ui do
            label(fn -> gettext("Revoke") end)
          end
        end

        action :recover do
          type :event
          event "recover"

          visible fn user, state ->
            user.state == :active and user.kind == :member and
              TableCells.can_manage?(user, state, "users.reset")
          end

          confirm fn _ -> gettext("Issue a new recovery code?") end

          ui do
            label(fn -> gettext("Issue recovery code") end)
          end
        end

        action :suspend do
          type :event
          event "suspend"

          visible fn user, state ->
            user.state == :active and TableCells.can_manage?(user, state, "users.disable")
          end

          confirm fn _ -> gettext("Disable this account and end its sessions?") end

          ui do
            label(fn -> gettext("Disable") end)
          end
        end

        action :reactivate do
          type :event
          event "reactivate"

          visible fn user, state ->
            user.state == :disabled and TableCells.can_manage?(user, state, "users.disable")
          end

          ui do
            label(fn -> gettext("Reactivate") end)
          end
        end

        action :manage_roles do
          type :event
          event "manage_roles"
          visible fn user, state -> TableCells.can_manage?(user, state, "roles.assign") end

          ui do
            label(fn -> gettext("Assign roles") end)
          end
        end
      end
    end
  end

  sqlite do
    table "accounts"
    repo Aldercove.Repo
  end

  attributes do
    uuid_primary_key :id
    attribute :language, :string
    attribute :login, :binary, sensitive?: true, public?: true
    attribute :email, :binary, sensitive?: true
    attribute :password_hash, :binary, sensitive?: true

    attribute :kind, :atom,
      constraints: [one_of: [:owner, :admin, :member]],
      default: :member,
      allow_nil?: false

    attribute :state, :atom,
      constraints: [one_of: [:pending, :active, :disabled]],
      default: :pending,
      allow_nil?: false

    attribute :role_ids, {:array, :uuid}, default: [], allow_nil?: false
    attribute :code, :binary, sensitive?: true
    attribute :deadline, :integer
    attribute :version, :integer, default: 1, allow_nil?: false
  end

  identities do
    identity :unique_login, [:login]
  end

  relationships do
    has_many :sessions, Aldercove.Session
  end

  actions do
    read :sign_in_with_password do
      get? true
      argument :login, :binary, allow_nil?: false, sensitive?: true

      argument :password, :string,
        allow_nil?: false,
        sensitive?: true,
        constraints: [trim?: false]

      filter expr(state == :active)
      prepare AshAuthentication.Strategy.Password.SignInPreparation
    end

    action :assign_roles, :string do
      transaction? true
      argument :id, :uuid, allow_nil?: false
      argument :kind, :atom, constraints: [one_of: [:admin, :member]], allow_nil?: false
      argument :role_ids, {:array, :uuid}, allow_nil?: false
      run Aldercove.Identity
    end

    action :reactivate, :string do
      transaction? true
      argument :id, :uuid, allow_nil?: false
      run Aldercove.Identity
    end

    action :suspend, :string do
      transaction? true
      argument :id, :uuid, allow_nil?: false
      run Aldercove.Identity
    end

    action :recover, :string do
      transaction? true
      argument :id, :uuid, allow_nil?: false
      run Aldercove.Identity
    end

    action :revoke_invitation, :string do
      transaction? true
      argument :id, :uuid, allow_nil?: false
      run Aldercove.Identity
    end

    action :renew, :string do
      transaction? true
      argument :id, :uuid, allow_nil?: false
      run Aldercove.Identity
    end

    action :invite_member, :string do
      transaction? true
      argument :email, :string, allow_nil?: false, sensitive?: true
      run Aldercove.Identity
    end

    defaults [:read]

    read :browse do
      pagination offset?: true, countable: true, required?: true, default_limit: 20
    end

    create :setup do
      accept [:code, :deadline]
      change set_attribute(:kind, :owner)

      emit Aldercove.Access.Signals, :account_changed,
        fields: [account_id: :id],
        values: [actor_id: actor(:id), operation: :setup]
    end

    create :invite do
      accept [:email, :login, :code, :deadline]
      require_attributes [:email, :login, :code, :deadline]

      emit Aldercove.Access.Signals, :account_changed,
        fields: [account_id: :id],
        values: [actor_id: actor(:id), operation: :invite]
    end

    update :set_language do
      require_atomic? false
      accept [:language]
      require_attributes [:language]
      validate one_of(:language, ["en", "de"])
    end

    update :issue_code do
      argument :operation, :atom,
        allow_nil?: false,
        constraints: [one_of: [:setup, :reset, :renew, :recover]]

      require_atomic? false
      accept [:code, :deadline]

      emit Aldercove.Access.Signals, :account_changed,
        fields: [account_id: :id],
        values: [actor_id: actor(:id), operation: arg(:operation)]
    end

    update :activate do
      argument :operation, :atom,
        allow_nil?: false,
        constraints: [one_of: [:activated, :recovered, :credentials_changed]]

      require_atomic? false
      accept [:email, :login, :password_hash]
      require_attributes [:email, :login, :password_hash]
      change set_attribute(:state, :active)
      change set_attribute(:code, nil)
      change set_attribute(:deadline, nil)

      emit Aldercove.Access.Signals, :account_changed,
        fields: [account_id: :id],
        values: [actor_id: actor(:id), operation: arg(:operation)]
    end

    update :assign do
      notifiers [Aldercove.AccessNotifier]
      require_atomic? false
      accept [:kind, :role_ids]

      change fn changeset, _ ->
        if changeset.data.state == :active do
          changeset
          |> Ash.Changeset.force_change_attribute(:code, nil)
          |> Ash.Changeset.force_change_attribute(:deadline, nil)
        else
          changeset
        end
      end

      emit Aldercove.Access.Signals, :account_changed,
        fields: [account_id: :id],
        values: [actor_id: actor(:id), operation: :assign]
    end

    update :disable do
      notifiers [Aldercove.AccessNotifier]
      require_atomic? false
      accept []
      change set_attribute(:state, :disabled)
      change set_attribute(:code, nil)
      change set_attribute(:deadline, nil)

      emit Aldercove.Access.Signals, :account_changed,
        fields: [account_id: :id],
        values: [actor_id: actor(:id), operation: :disable]
    end

    update :enable do
      require_atomic? false
      accept []
      change set_attribute(:state, :active)

      emit Aldercove.Access.Signals, :account_changed,
        fields: [account_id: :id],
        values: [actor_id: actor(:id), operation: :enable]
    end

    destroy :revoke do
      validate attribute_equals(:state, :pending)

      emit Aldercove.Access.Signals, :account_changed,
        fields: [account_id: :id],
        values: [actor_id: actor(:id), operation: :revoke]
    end
  end

  changes do
    change optimistic_lock(:version), on: [:update]
  end

  field_policies do
    private_fields :include

    field_policy :password_hash do
      authorize_if AshAuthentication.Checks.AshAuthenticationInteraction
    end

    field_policy [:login, :code] do
      forbid_if always()
    end

    field_policy :* do
      authorize_if always()
    end
  end

  policies do
    policy action(:sign_in_with_password) do
      authorize_if AshAuthentication.Checks.AshAuthenticationInteraction
    end

    policy action(:assign_roles) do
      authorize_if {Aldercove.Allowed, permission: "roles.assign"}
    end

    policy action([:reactivate, :suspend]) do
      authorize_if {Aldercove.Allowed, permission: "users.disable"}
    end

    policy action(:recover) do
      authorize_if {Aldercove.Allowed, permission: "users.reset"}
    end

    policy action(:revoke_invitation) do
      authorize_if {Aldercove.Allowed, permission: "users.revoke"}
    end

    policy action([:renew, :invite_member]) do
      authorize_if {Aldercove.Allowed, permission: "users.invite"}
    end

    policy action([:read, :browse]) do
      authorize_if {Aldercove.Allowed, permission: "users.view"}
    end
  end
end
