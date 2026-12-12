defmodule Workspace.Accounts do
  @moduledoc """
  Invite-only accounts. Codes are scoped by the kind and activation state of
  their owner. Only the local release command can issue codes for the admin.
  """
  import Ecto.Query
  require Logger

  alias Workspace.{Access, Audit, Changes, Repo}
  alias Workspace.Accounts.{Avatar, Session, User}

  @admin_ttl 15 * 60
  @invite_ttl 48 * 60 * 60
  @session_ttl 12 * 60 * 60

  def setup_required? do
    Repo.exists?(from u in User, where: u.kind == :owner and is_nil(u.password_hash))
  end

  def list_users(actor) do
    with :ok <- Access.authorize(actor, {:users, :view}) do
      time = now()

      rows =
        Repo.all(from u in User, where: u.kind in [:member, :admin], preload: [:roles])
        |> Enum.sort_by(& &1.email)
        |> Enum.map(fn user ->
          %{
            id: user.id,
            email: user.email,
            version: user.version,
            status: User.status(user, time),
            link_expires_at: valid_expiry(user.code_expires_at, time),
            base_role: Access.base_role(user),
            roles: Enum.sort(Enum.map(user.roles, & &1.name)),
            manageable: Access.can_manage?(actor, user)
          }
        end)

      {:ok, rows}
    end
  end

  defp valid_expiry(nil, _now), do: nil
  defp valid_expiry(expiry, now), do: if(DateTime.after?(expiry, now), do: expiry)

  def issue_admin_code(action) when action in [:setup, :reset] do
    code = random_token()
    query = for_action(action)

    Repo.transact(fn ->
      case Repo.one(query) do
        nil ->
          {:error, :wrong_state}

        user ->
          {1, _} = Repo.update_all(query, set: code_fields(code, @admin_ttl))
          Audit.record!(nil, "admin.#{action}_issued", user.id)
          {:ok, code}
      end
    end)
  end

  def invite(actor, email) do
    Access.change(actor, {:users, :invite}, fn current ->
      address = User.normalize_email(email)

      cond do
        not User.valid_email?(address) ->
          {:error, :invalid_email}

        Repo.exists?(from u in User, where: u.email_lookup == ^User.email_lookup(address)) ->
          {:error, :already_exists}

        true ->
          code = random_token()

          user =
            %User{email: address, email_lookup: User.email_lookup(address)}
            |> Ecto.Changeset.change(code_fields(code, @invite_ttl))
            |> Repo.insert!()

          Audit.record!(current.id, "invitation.issued", user.id)
          {:ok, %{email: user.email, code: code, version: user.version}}
      end
    end)
  end

  def renew_invitation(actor, id, version) do
    change_member(actor, :invite, id, version, fn user ->
      if user.password_hash do
        {:error, :not_pending}
      else
        issue_link(actor, user, "invitation.renewed", @invite_ttl)
      end
    end)
  end

  def revoke_invitation(actor, id, version) do
    change_member(actor, :revoke, id, version, fn user ->
      if user.password_hash do
        {:error, :not_pending}
      else
        Repo.delete!(user)
        Audit.record!(actor.id, "invitation.revoked", id)
        {:ok, :revoked}
      end
    end)
  end

  def issue_recovery(actor, id, version) do
    change_member(actor, :reset, id, version, fn user ->
      if User.active?(user) do
        issue_link(actor, user, "recovery.issued", @admin_ttl)
      else
        {:error, :inactive}
      end
    end)
  end

  defp issue_link(actor, user, event, ttl) do
    code = random_token()
    user = update_member!(user, code_fields(code, ttl))
    Audit.record!(actor.id, event, user.id)
    {:ok, %{email: user.email, code: code, version: user.version}}
  end

  def set_enabled(actor, id, version, enabled) when is_boolean(enabled) do
    change_member(actor, :disable, id, version, fn user ->
      if is_nil(user.password_hash) or User.active?(user) == enabled do
        {:error, :stale}
      else
        update_member!(user,
          disabled_at: if(enabled, do: nil, else: now()),
          code_hash: nil,
          code_expires_at: nil
        )

        Repo.delete_all(from s in Session, where: s.user_id == ^id)
        Audit.record!(actor.id, if(enabled, do: "user.enabled", else: "user.disabled"), id)
        {:ok, :updated}
      end
    end)
  end

  defp change_member(actor, action, id, version, fun) do
    Access.change(actor, {:users, action}, fn current ->
      user = Repo.get(User, id) |> Repo.preload(:roles)

      cond do
        is_nil(user) -> {:error, :not_found}
        not Access.can_manage?(current, user) -> {:error, :forbidden}
        user.version != version -> {:error, :stale}
        true -> fun.(user)
      end
    end)
  end

  defp update_member!(user, fields) do
    user
    |> Ecto.Changeset.change(fields)
    |> Ecto.Changeset.optimistic_lock(:version)
    |> Repo.update!()
  end

  @doc "Redeems a single-use code and invalidates prior sessions in the same transaction."
  def set_password(action, params) when action in [:setup, :register, :reset, :recover] do
    email = User.normalize_email(params["email"])
    password = params["password"]
    code = params["code"]

    cond do
      action != :reset and not User.valid_email?(email) ->
        {:error, :invalid_email}

      not is_binary(code) ->
        {:error, :invalid_code}

      true ->
        with :ok <- validate_password(params),
             do: redeem(action, email, String.trim(code), password)
    end
  end

  defp redeem(action, email, code, password) do
    query = for_action(action) |> where([u], u.code_hash == ^digest(code))

    query =
      if action in [:register, :recover],
        do: where(query, [u], u.email_lookup == ^User.email_lookup(email)),
        else: query

    with %User{} = user <- Repo.one(unexpired(query)) do
      # Keep the expensive hash outside SQLite's write lock. Recheck the
      # token, expiry and account state in the write itself.
      fields = [
        email: user.email || email,
        email_lookup: User.email_lookup(user.email || email),
        password_hash: Argon2.hash_pwd_salt(password),
        code_hash: nil,
        code_expires_at: nil,
        updated_at: now()
      ]

      Repo.transact(fn ->
        case Repo.update_all(unexpired(query), set: fields, inc: [version: 1]) do
          {1, _} ->
            Repo.delete_all(from s in Session, where: s.user_id == ^user.id)
            Audit.record!(user.id, "account.#{action}", user.id)
            {:ok, user.id}

          {0, _} ->
            {:error, :invalid_code}
        end
      end)
      |> Changes.publish(:password, user.id)
    else
      nil -> {:error, :invalid_code}
    end
  end

  defp for_action(:setup),
    do: from(u in User, where: u.kind == :owner and is_nil(u.password_hash))

  defp for_action(:reset),
    do: from(u in User, where: u.kind == :owner and not is_nil(u.password_hash))

  defp for_action(:register),
    do: from(u in User, where: u.kind in [:member, :admin] and is_nil(u.password_hash))

  defp for_action(:recover),
    do:
      from(u in User,
        where:
          u.kind in [:member, :admin] and not is_nil(u.password_hash) and is_nil(u.disabled_at)
      )

  defp unexpired(query), do: where(query, [u], u.code_expires_at > ^now())

  defp code_fields(code, ttl) do
    [code_hash: digest(code), code_expires_at: DateTime.add(now(), ttl), updated_at: now()]
  end

  defp validate_password(params) do
    password = params["password"]

    cond do
      not is_binary(password) or byte_size(password) > 512 or not String.valid?(password) or
          String.length(password) not in 12..128 ->
        {:error, :invalid_password}

      password != params["password_confirmation"] ->
        {:error, :mismatch}

      true ->
        :ok
    end
  end

  @doc "Reauthenticate and rotate only the caller's session, preserving its absolute deadline."
  def change_credentials(actor, token, field, params) when field in [:email, :password] do
    with :ok <- Access.authorize(actor, {:account, :manage}),
         true <- valid_credentials?(actor, params["current_password"]),
         {:ok, fields} <- credential_fields(actor, field, params) do
      Access.change(actor, {:account, :manage}, fn current ->
        with true <- current.version == actor.version,
             {:ok, replacement} <- rotate_session(current.id, token),
             {:ok, _} <- save_credentials(current, fields) do
          Audit.record!(current.id, "account.#{field}_changed", current.id)
          {:ok, replacement}
        else
          false -> {:error, :stale}
          {:error, %Ecto.Changeset{}} -> {:error, :already_exists}
          error -> error
        end
      end)
    else
      false -> {:error, :invalid_credentials}
      error -> error
    end
  end

  defp save_credentials(user, fields) do
    user
    |> Ecto.Changeset.change(fields ++ [code_hash: nil, code_expires_at: nil])
    |> Ecto.Changeset.optimistic_lock(:version)
    |> Ecto.Changeset.unique_constraint(:email_lookup)
    |> Repo.update()
  end

  defp credential_fields(actor, :email, params) do
    email = User.normalize_email(params["email"])

    cond do
      not User.valid_email?(email) -> {:error, :invalid_email}
      email == actor.email -> {:error, :unchanged}
      true -> {:ok, [email: email, email_lookup: User.email_lookup(email)]}
    end
  end

  defp credential_fields(_actor, :password, params) do
    with :ok <- validate_password(params) do
      if params["password"] == params["current_password"],
        do: {:error, :unchanged},
        else: {:ok, [password_hash: Argon2.hash_pwd_salt(params["password"])]}
    end
  end

  defp rotate_session(user_id, token) when is_binary(token) do
    replacement = random_token()
    hash = digest(replacement)
    time = now()
    cutoff = DateTime.add(time, -Session.idle_seconds())
    sessions = from s in Session, where: s.user_id == ^user_id

    current =
      from s in sessions,
        where:
          s.token_hash == ^digest(token) and
            s.expires_at > ^time and s.last_seen_at > ^cutoff

    case Repo.update_all(current, set: [token_hash: hash, last_seen_at: time]) do
      {1, _} ->
        Repo.delete_all(from s in sessions, where: s.token_hash != ^hash)
        {:ok, replacement}

      {0, _} ->
        {:error, :forbidden}
    end
  end

  defp rotate_session(_, _), do: {:error, :forbidden}

  def log_in(email, password) do
    user = Repo.get_by(User, email_lookup: User.email_lookup(email))

    if valid_credentials?(user, password) do
      token = random_token()

      Repo.transact(fn ->
        if Repo.exists?(
             from u in User,
               where: u.id == ^user.id and u.version == ^user.version and is_nil(u.disabled_at)
           ) do
          time = now()
          cutoff = DateTime.add(time, -Session.idle_seconds())

          Repo.delete_all(
            from s in Session, where: s.expires_at <= ^time or s.last_seen_at <= ^cutoff
          )

          Repo.insert!(%Session{
            user_id: user.id,
            token_hash: digest(token),
            last_seen_at: time,
            expires_at: DateTime.add(time, @session_ttl)
          })

          {:ok, {Repo.preload(user, :roles), token}}
        else
          {:error, :invalid_credentials}
        end
      end)
    else
      {:error, :invalid_credentials}
    end
  end

  defp valid_credentials?(%User{password_hash: hash, disabled_at: nil}, password)
       when is_binary(hash) and is_binary(password) and byte_size(password) <= 512,
       do: Argon2.verify_pass(password, hash)

  defp valid_credentials?(_, _), do: Argon2.no_user_verify()

  def current_user(token, touch? \\ true) do
    case session(session_hash(token), touch?) do
      {user, _deadline} -> user
      nil -> nil
    end
  end

  def session_hash(token) when is_binary(token), do: digest(token)
  def session_hash(_), do: nil

  @doc "Only real user activity may extend the idle deadline. Never extend absolute expiry."
  def session(nil, _touch?), do: nil

  def session(hash, touch?) do
    time = now()
    cutoff = DateTime.add(time, -Session.idle_seconds())

    query =
      from s in Session,
        join: u in assoc(s, :user),
        left_join: a in Avatar,
        on: a.user_id == u.id,
        where:
          s.token_hash == ^hash and s.expires_at > ^time and s.last_seen_at > ^cutoff and
            is_nil(u.disabled_at),
        select: {merge(u, %{has_avatar: not is_nil(a.user_id)}), s.last_seen_at, s.expires_at}

    case Repo.one(query) do
      nil ->
        nil

      {user, seen, expires} ->
        seen =
          if touch? and DateTime.diff(time, seen) >= 30, do: touch(hash, seen, time), else: seen

        deadline = min(DateTime.to_unix(seen) + Session.idle_seconds(), DateTime.to_unix(expires))
        {Repo.preload(user, :roles), deadline * 1000}
    end
  end

  defp touch(hash, seen, time) do
    case Repo.update_all(
           from(s in Session, where: s.token_hash == ^hash and s.last_seen_at == ^seen),
           set: [last_seen_at: time]
         ) do
      {1, _} -> time
      {0, _} -> seen
    end
  end

  def log_out(token) when is_binary(token) do
    {deleted, _} = Repo.delete_all(from s in Session, where: s.token_hash == ^digest(token))

    if deleted == 1 do
      Logger.info("Signed out", event: "session.ended")
      Changes.recheck_sessions()
    end

    :ok
  end

  def log_out(_), do: :ok

  defp random_token, do: :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
  defp digest(token), do: :crypto.hash(:sha256, token)
  defp now, do: DateTime.utc_now(:second)
end
