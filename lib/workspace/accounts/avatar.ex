defmodule Workspace.Accounts.Avatar do
  @moduledoc "Private profile images. Only the authenticated account determines ownership."
  use Ecto.Schema
  alias Workspace.{Access, Audit, Icon, Repo}

  @primary_key {:user_id, :id, autogenerate: false}
  schema "avatars" do
    field :image, Workspace.Encrypted, context: "avatars.image", inner: :binary, redact: true
  end

  def get(actor) do
    with :ok <- Access.authorize(actor, {:account, :view}) do
      case Repo.get(__MODULE__, actor.id) do
        nil -> {:error, :not_found}
        avatar -> {:ok, avatar.image}
      end
    end
  end

  def update(actor, pixels) do
    with :ok <- Access.authorize(actor, {:account, :manage}),
         {:ok, image} <- image(pixels) do
      Access.change(actor, {:account, :manage}, fn current ->
        if actor.version == current.version, do: save(current, image), else: {:error, :stale}
      end)
    end
  end

  defp image(:remove), do: {:ok, nil}
  defp image(pixels), do: Icon.encode(pixels)

  defp save(user, image) do
    avatar = Repo.get(__MODULE__, user.id) || %__MODULE__{user_id: user.id}

    if avatar.image == image do
      Access.unchanged(user.version)
    else
      if image do
        Repo.insert_or_update!(Ecto.Changeset.change(avatar, image: image))
      else
        Repo.delete!(avatar)
      end

      updated = Repo.update!(Ecto.Changeset.optimistic_lock(user, :version), force: true)
      Audit.record!(user.id, "account.avatar_changed", user.id)
      {:ok, updated.version}
    end
  end
end
