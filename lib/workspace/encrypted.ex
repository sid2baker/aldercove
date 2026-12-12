defmodule Workspace.Encrypted do
  @moduledoc "Randomized, authenticated Ecto fields. Equality searches require a separate keyed index."
  use Ecto.ParameterizedType
  alias Workspace.Crypto

  def init(opts), do: {Keyword.fetch!(opts, :context), Keyword.get(opts, :inner, :string)}
  def type(_), do: :binary
  def cast(value, {_, type}), do: Ecto.Type.cast(type, value)

  def dump(nil, _, _), do: {:ok, nil}

  def dump(value, _, {context, type}) do
    with {:ok, value} <- Ecto.Type.dump(type, value) do
      bytes = if type in [:binary, :string], do: value, else: Jason.encode!(value)
      {:ok, Crypto.encrypt(context, bytes)}
    end
  end

  def load(nil, _, _), do: {:ok, nil}

  def load(bytes, _, {context, type}) do
    plaintext = Crypto.decrypt!(context, bytes)
    value = if type in [:binary, :string], do: plaintext, else: Jason.decode!(plaintext)
    Ecto.Type.load(type, value)
  end
end
