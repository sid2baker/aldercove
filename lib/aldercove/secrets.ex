defmodule Aldercove.Secrets do
  def token, do: Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)
  def digest(token), do: :crypto.hash(:sha256, token)
  defp key, do: Application.fetch_env!(:aldercove, :key)
  def lookup(email), do: :crypto.mac(:hmac, :sha256, key(), "login:" <> email)

  def seal(value, purpose) do
    iv = :crypto.strong_rand_bytes(12)
    {data, tag} = :crypto.crypto_one_time_aead(:aes_256_gcm, key(), iv, value, purpose, true)
    iv <> tag <> data
  end

  def open(<<iv::binary-size(12), tag::binary-size(16), data::binary>>, purpose) do
    :crypto.crypto_one_time_aead(:aes_256_gcm, key(), iv, data, purpose, tag, false)
  end
end
