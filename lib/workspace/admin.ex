defmodule Workspace.Admin do
  @moduledoc "Offline release commands that share the application's local database."
  alias Workspace.{Accounts, Repo}

  def main([command]) when command in ["setup", "reset"] do
    action = if command == "setup", do: :setup, else: :reset

    {:ok, result, _} =
      Ecto.Migrator.with_repo(Repo, fn repo ->
        repo.verify_key!()
        Accounts.issue_admin_code(action)
      end)

    case result do
      {:ok, code} when action == :setup ->
        origin = Application.fetch_env!(:workspace, :public_url)
        IO.puts("Einrichtungslink (einmalig, 15 Minuten gültig)")
        IO.puts(URI.merge(origin, "/setup##{code}"))

      {:ok, code} ->
        IO.puts("Einmalcode für /reset (15 Minuten gültig)")
        IO.puts(code)

      {:error, :wrong_state} ->
        IO.puts(
          :stderr,
          if(action == :setup,
            do: "Admin bereits eingerichtet.",
            else: "Bitte zuerst das Admin-Konto einrichten."
          )
        )

        System.halt(1)
    end
  end
end
