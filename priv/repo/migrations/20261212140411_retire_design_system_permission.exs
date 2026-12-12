defmodule Workspace.Repo.Migrations.RetireDesignSystemPermission do
  use Ecto.Migration

  def up do
    # Seeing component examples never implies permission to change public branding.
    execute """
    UPDATE roles
       SET permissions = (
             SELECT json_group_array(value) FROM json_each(roles.permissions)
              WHERE value != 'design_system.view'
           ),
           version = version + 1,
           updated_at = CURRENT_TIMESTAMP
     WHERE EXISTS (
             SELECT 1 FROM json_each(roles.permissions) WHERE value = 'design_system.view'
           )
    """
  end
end
