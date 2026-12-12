defmodule Workspace.Repo.Migrations.ApplyBrandingPreset do
  use Ecto.Migration
  alias Workspace.{Branding.Preset, Crypto}

  # The migration ledger records first use even with no preset selected.
  # Never reapply defaults after an admin changes the name or removes a logo.
  def up do
    preset = Application.get_env(:workspace, :preset)

    if preset not in [nil, ""] do
      repo().verify_key!()
      sql = "SELECT name FROM branding WHERE id = 1 AND version = 1 AND logo IS NULL"

      case repo().query!(sql).rows do
        [[name]] -> seed(Crypto.decrypt!("branding.name", name), preset)
        [] -> :ok
      end
    end
  end

  defp seed(current, preset) do
    %{name: name, logo: logo} = Preset.load!(preset)

    # Older installs displayed their bundled logo without storing it.
    if current in ["Workspace", name] do
      repo().query!(
        "UPDATE branding SET name = ?, logo = ?, version = version + 1 WHERE id = 1",
        [
          {:blob, Crypto.encrypt("branding.name", name)},
          if(logo, do: {:blob, Crypto.encrypt("branding.logo", logo)})
        ]
      )
    end
  end
end
