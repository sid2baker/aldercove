defmodule Aldercove.Identity do
  @moduledoc "Local setup, credential exchange and session lifetime."
  alias Aldercove.{Account, Password, Repo, Role, Secrets, Session}
  require Ash.Query

  def now, do: System.system_time(:second)

  # Local operator only. Never expose setup or owner reset through HTTP.
  def setup do
    Repo.transact(fn ->
      case Account |> Ash.Query.filter(kind: :owner) |> Ash.read_one!(authorize?: false) do
        nil -> issue(nil, :setup, nil, %{})
        %{state: :pending} = owner -> issue(owner, :setup, nil, %{})
        _ -> {:error, :closed}
      end
    end)
  end

  def reset_owner do
    Repo.transact(fn ->
      case Account |> Ash.Query.filter(kind: :owner) |> Ash.read_one!(authorize?: false) do
        %{state: :active} = owner -> issue(owner, :reset, nil, %{})
        _ -> {:error, :closed}
      end
    end)
  end

  defp address(value) do
    with {:ok, email} <- normalize_email(value) do
      {:ok, %{login: Secrets.lookup(email), email: Secrets.seal(email, "email")}}
    end
  end

  defp normalize_email(value) do
    email = value |> String.trim() |> String.downcase()

    if byte_size(email) <= 254 and Regex.match?(~r/\A[^\s@]+@[^\s@]+\.[^\s@]+\z/u, email),
      do: {:ok, email},
      else: {:error, :invalid_email}
  end

  defp issue(account, operation, actor_id, attrs) do
    token = Secrets.token()
    ttl = if operation in [:invite, :renew], do: 48 * 3600, else: 900
    attrs = Map.merge(attrs, %{code: Secrets.digest(token), deadline: now() + ttl})

    opts = [actor: %{id: actor_id}, authorize?: false]

    result =
      if account do
        Ash.update(account, Map.put(attrs, :operation, operation), [action: :issue_code] ++ opts)
      else
        Ash.create(Account, attrs, [action: operation] ++ opts)
      end

    with {:ok, _} <- result, do: {:ok, token}
  end

  def redeem(code, email, password) when is_binary(code) and byte_size(password) <= 512 do
    with true <- String.length(password) in 12..128,
         {:ok, attrs} <- address(email),
         %{id: id} <- recipient(code, attrs.login) do
      {:ok, hash} = Password.hash(password)

      Repo.transact(fn ->
        with %{id: ^id} = account <- recipient(code, attrs.login),
             operation = if(account.state == :pending, do: :activated, else: :recovered),
             {:ok, _} <-
               Ash.update(
                 account,
                 Map.merge(attrs, %{password_hash: hash, operation: operation}),
                 action: :activate,
                 actor: %{id: id},
                 authorize?: false
               ) do
          end_sessions(id)
          {:ok, id}
        else
          _ -> {:error, :invalid}
        end
      end)
      |> notify()
    else
      _ -> {:error, :invalid}
    end
  end

  def redeem(_, _, _), do: {:error, :invalid}

  defp recipient(code, login) do
    user =
      Account |> Ash.Query.filter(code: Secrets.digest(code)) |> Ash.read_one!(authorize?: false)

    if user && user.state != :disabled && user.deadline > now() && user.login in [nil, login],
      do: user
  end

  def sign_in(email, password) when is_binary(email) and byte_size(password) <= 512 do
    with {:ok, email} <- normalize_email(email),
         login = Secrets.lookup(email),
         {:ok, %Account{id: id, password_hash: hash}} <- Password.authenticate(login, password) do
      # Recheck credentials inside the transaction after the expensive password check.
      Repo.transact(fn ->
        case Ash.get!(Account, id, authorize?: false, not_found_error?: false) do
          %{state: :active, password_hash: ^hash, login: ^login} ->
            start_session(id)

          _ ->
            {:error, :invalid}
        end
      end)
    else
      _ -> {:error, :invalid}
    end
  end

  def sign_in(_, _), do: {:error, :invalid}

  def change_credentials(token, current_password, email, password)
      when byte_size(current_password) <= 512 and byte_size(password) <= 512 do
    with {:ok, actor} <- current(token),
         true <- password == "" or String.length(password) in 12..128,
         {:ok, attrs} <- address(email),
         account <- Ash.get!(Account, actor.id, authorize?: false),
         true <- Password.valid?(current_password, account.password_hash),
         {:ok, hash} <- replacement_hash(password, account.password_hash) do
      Repo.transact(fn ->
        with {:ok, _} <- current(token),
             {:ok, _} <-
               Ash.update(
                 account,
                 Map.merge(attrs, %{password_hash: hash, operation: :credentials_changed}),
                 action: :activate,
                 actor: actor,
                 authorize?: false
               ) do
          end_sessions(actor.id)
          start_session(actor.id)
        end
      end)
      |> notify()
    else
      _ -> {:error, :invalid}
    end
  end

  def change_credentials(_, _, _, _), do: {:error, :invalid}

  defp replacement_hash("", hash), do: {:ok, hash}
  defp replacement_hash(password, _), do: Password.hash(password)

  defp notify({:ok, _} = result) do
    Phoenix.PubSub.broadcast(Aldercove.PubSub, "access", :check)
    result
  end

  defp notify(result), do: result

  defp start_session(id) do
    token = Secrets.token()

    with {:ok, _} <-
           Ash.create(
             Session,
             %{account_id: id, digest: Secrets.digest(token)},
             action: :sign_in,
             authorize?: false
           ),
         do: {:ok, token}
  end

  defp session(token) when is_binary(token) do
    Session |> Ash.Query.filter(digest: Secrets.digest(token)) |> Ash.read_one!(authorize?: false)
  end

  defp session(_), do: nil

  def current(%Session{id: id}) do
    Session |> Ash.get!(id, authorize?: false, not_found_error?: false) |> current_actor()
  end

  def current(token), do: current_actor(session(token))

  defp current_actor(session) do
    with %Session{} = s <- session,
         %{state: :active} = account <- Ash.get!(Account, s.account_id, authorize?: false) do
      {:ok,
       %{id: account.id, kind: account.kind, language: account.language, grants: grants(account)}}
    else
      _ -> {:error, :unauthorized}
    end
  end

  def set_language(token, language) do
    Repo.transact(fn ->
      with {:ok, actor} <- current(token),
           {:ok, account} <- Ash.get(Account, actor.id, authorize?: false),
           {:ok, account} <-
             Ash.update(account, %{language: language}, action: :set_language, authorize?: false) do
        {:ok, account.language}
      end
    end)
  end

  def sign_out(token) do
    if s = session(token) do
      :ok = Ash.destroy(s, action: :sign_out, authorize?: false)
      Phoenix.PubSub.broadcast(Aldercove.PubSub, "access", :check)
    end

    :ok
  end

  defp end_sessions(id) do
    Session
    |> Ash.Query.filter(account_id == ^id)
    |> Ash.read!(authorize?: false)
    |> Enum.each(&Ash.destroy!(&1, action: :sign_out, authorize?: false))
  end

  @custom ~w(users.view users.invite users.revoke users.disable users.reset roles.view roles.manage roles.assign audit.view scans.view scans.delete medication.review medication.delete)
  def permissions, do: @custom
  defp grants(%{kind: kind}) when kind in [:owner, :admin], do: ["branding.manage" | @custom]
  defp grants(%{role_ids: []}), do: []

  defp grants(%{role_ids: ids}) do
    Role
    |> Ash.Query.filter(id in ^ids)
    |> Ash.read!(authorize?: false)
    |> Enum.flat_map(& &1.permissions)
    |> Enum.uniq()
  end

  use Ash.Resource.Actions.Implementation
  @impl true
  def run(input, _opts, context) do
    # Ash authorizes generic actions before opening the transaction. Recheck under the write lock.
    with true <- Repo.in_transaction?(),
         true <- Ash.can?(input, context.actor),
         {:ok, actor} <- current(context.actor),
         {:ok, result} <- perform(input.action.name, actor, input.arguments) do
      {:ok, result}
    else
      _ -> {:error, "rejected"}
    end
  end

  defp perform(:invite_member, actor, %{email: email}) do
    with {:ok, attrs} <- address(email), do: issue(nil, :invite, actor.id, attrs)
  end

  defp perform(:define_role, actor, params), do: define_role(actor, params)
  defp perform(:set_brand, actor, params), do: rename(actor, params)

  defp perform(operation, actor, %{id: id} = params) do
    with %Account{} = target <- Ash.get!(Account, id, authorize?: false, not_found_error?: false),
         true <- target.id != actor.id and target.kind != :owner,
         [] <- grants(target) -- actor.grants do
      case {operation, target.state} do
        {:renew, :pending} ->
          issue(target, :renew, actor.id, %{})

        {:recover, :active} when target.kind == :member ->
          issue(target, :recover, actor.id, %{})

        {:revoke_invitation, :pending} ->
          with :ok <- Ash.destroy(target, action: :revoke, actor: actor, authorize?: false),
               do: {:ok, id}

        {:suspend, :active} ->
          end_sessions(id)
          update(actor, target, :disable, %{})

        {:reactivate, :disabled} ->
          update(actor, target, :enable, %{})

        {:assign_roles, _} ->
          roles = params.role_ids

          with true <-
                 Enum.all?(roles, &Ash.get!(Role, &1, authorize?: false, not_found_error?: false)),
               true <- params.kind == :member or actor.kind in [:owner, :admin],
               [] <- grants(params) -- actor.grants do
            update(actor, target, :assign, Map.take(params, [:role_ids, :kind]))
          else
            _ -> {:error, :forbidden}
          end

        _ ->
          {:error, :invalid}
      end
    else
      _ -> {:error, :forbidden}
    end
  end

  defp update(actor, target, action, attrs) do
    with {:ok, _} <- Ash.update(target, attrs, action: action, actor: actor, authorize?: false),
         do: {:ok, target.id}
  end

  defp define_role(actor, params) do
    grants = Enum.uniq(params.permissions)

    with [] <- grants -- @custom,
         [] <- grants -- actor.grants,
         true <-
           Enum.all?(grants, fn permission ->
             view =
               case String.split(permission, ".") do
                 ["medication", _] -> "medication.review"
                 [group, _] -> group <> ".view"
               end

             view in grants and (permission != "roles.assign" or "users.view" in grants)
           end),
         {:ok, role} <-
           Ash.create(Role, %{name: Secrets.seal(params.name, "role"), permissions: grants},
             action: :define,
             actor: actor,
             authorize?: false
           ) do
      {:ok, role.id}
    else
      _ -> {:error, :forbidden}
    end
  end

  defp rename(actor, %{name: name, version: version}) do
    attrs = %{name: Secrets.seal(name, "brand")}

    case Ash.read_one!(Aldercove.Brand) do
      nil when version == 0 ->
        with {:ok, brand} <-
               Ash.create(Aldercove.Brand, attrs,
                 action: :initialize,
                 actor: actor,
                 authorize?: false
               ),
             do: {:ok, brand.id}

      %{version: ^version} = brand ->
        update(actor, brand, :rename, attrs)

      _ ->
        {:error, :stale}
    end
  end
end
