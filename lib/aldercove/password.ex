defmodule Aldercove.Password do
  @moduledoc "Use AshAuthentication's Argon2id provider, including for existing binary hashes."
  @behaviour AshAuthentication.HashProvider
  alias AshAuthentication.Argon2Provider

  def authenticate(login, password) do
    strategy = AshAuthentication.Info.strategy!(Aldercove.Account, :password)
    params = %{login: login, password: password}
    AshAuthentication.Strategy.action(strategy, :sign_in, params, authorize?: true)
  end

  @impl true
  defdelegate hash(password), to: Argon2Provider
  @impl true
  defdelegate simulate(), to: Argon2Provider

  # Older accounts stored the salt and digest without the Argon2 parameters.
  @impl true
  def valid?(password, <<salt::binary-size(16), digest::binary-size(32)>>) do
    encoded =
      "$argon2id$v=19$m=65536,t=3,p=1$" <>
        Base.encode64(salt, padding: false) <> "$" <> Base.encode64(digest, padding: false)

    Argon2Provider.valid?(password, encoded)
  end

  def valid?(password, hash), do: Argon2Provider.valid?(password, hash)
end
