defmodule Workspace.Repo do
  use Ecto.Repo,
    otp_app: :workspace,
    adapter: Ecto.Adapters.SQLite3

  @doc "Check the database key before accepting requests or running release commands."
  def verify_key! do
    case query!("SELECT marker FROM data_key_check").rows do
      [[marker]] -> "v1" = Workspace.Crypto.decrypt!("key-check", marker)
      _ -> raise "Missing or invalid database key check"
    end

    :ok
  end
end
