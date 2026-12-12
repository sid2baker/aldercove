defmodule Workspace.Crypto do
  @moduledoc """
  Versioned AES-256-GCM values. The context is a stable field identifier.
  Never reuse a context for data with a different meaning.
  """
  @version 1
  @nonce_bytes 12
  @tag_bytes 16

  @spec encrypt(String.t(), binary()) :: binary()
  def encrypt(context, plaintext) when is_binary(plaintext) do
    nonce = :crypto.strong_rand_bytes(@nonce_bytes)

    {ciphertext, tag} =
      :crypto.crypto_one_time_aead(
        :aes_256_gcm,
        key(),
        nonce,
        plaintext,
        aad(context),
        @tag_bytes,
        true
      )

    <<@version, nonce::binary, tag::binary, ciphertext::binary>>
  end

  @spec decrypt!(String.t(), binary()) :: binary()
  def decrypt!(
        context,
        <<@version, nonce::binary-size(@nonce_bytes), tag::binary-size(@tag_bytes),
          ciphertext::binary>>
      ) do
    case :crypto.crypto_one_time_aead(
           :aes_256_gcm,
           key(),
           nonce,
           ciphertext,
           aad(context),
           tag,
           false
         ) do
      :error -> invalid!()
      plaintext -> plaintext
    end
  end

  def decrypt!(_, _), do: invalid!()

  @spec lookup(String.t(), String.t()) :: binary()
  def lookup(context, normalized) do
    key = Application.fetch_env!(:workspace, :lookup_key)
    :crypto.mac(:hmac, :sha256, key, [context, 0, normalized])
  end

  defp key, do: Application.fetch_env!(:workspace, :field_key)

  defp aad(context),
    do: [<<@version>>, Application.fetch_env!(:workspace, :field_prefix), context]

  defp invalid! do
    raise "Encrypted data failed authentication. Check DATA_ENCRYPTION_KEY and database integrity."
  end
end
