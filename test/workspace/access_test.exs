defmodule Workspace.AccessTest do
  use ExUnit.Case, async: true

  alias Workspace.{Access, Accounts.User}
  alias WorkspaceWeb.Modules

  test "all assignable actions appear once in the editor with valid prerequisites" do
    owner = %User{id: 1, kind: :owner, password_hash: "test"}
    rights = owner |> Access.grants() |> Modules.permission_groups() |> Enum.flat_map(& &1.rights)

    keys =
      for {feature, actions} <- Access.catalog(),
          action <- actions,
          do: Access.key({feature, action})

    assert Enum.sort(Enum.map(rights, & &1.key)) == Enum.sort(keys)

    for right <- rights do
      assert right.label != ""
      assert Access.valid_grants?([right.key | right.requires])
    end
  end

  test "only active actors see modules, and unlisted actions and modules are denied" do
    admin = %User{id: 1, kind: :owner, password_hash: "test"}
    assert Access.allowed?(admin, {:users, :view})
    refute Access.allowed?(admin, {:users, :unknown})
    refute Access.allowed?(admin, {:unknown, :view})

    for actor <- [nil, %{admin | password_hash: nil}, %{admin | kind: :unassigned}] do
      assert Modules.visible_to(actor) == []
      refute Access.allowed?(actor, {:users, :invite})
    end
  end
end
