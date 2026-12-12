defmodule Workspace.Branding do
  @moduledoc "Public organization identity, editable only by administrators."
  use Ecto.Schema
  import Ecto.Query
  alias Workspace.{Access, Audit, Encrypted, Icon, Repo}

  schema "branding" do
    field :name, Encrypted, context: "branding.name", redact: true
    field :logo, Encrypted, context: "branding.logo", inner: :binary, redact: true
    field :version, :integer
  end

  def current do
    Repo.one!(
      from b in __MODULE__,
        where: b.id == 1,
        select: %{name: b.name, version: b.version, has_logo: not is_nil(b.logo)}
    )
  end

  def logo do
    Repo.one!(from b in __MODULE__, where: b.id == 1, select: b.logo)
  end

  def update(actor, version, name, logo \\ :keep) do
    with :ok <- Access.authorize(actor, {:branding, :manage}),
         {:ok, name} <- normalize_name(name),
         {:ok, fields} <- logo_fields(logo) do
      Access.change(actor, {:branding, :manage}, fn current ->
        brand = Repo.get!(__MODULE__, 1)
        changes = Ecto.Changeset.change(brand, [name: name] ++ fields)

        cond do
          brand.version != version ->
            {:error, :stale}

          changes.changes == %{} ->
            Access.unchanged(brand.version)

          true ->
            saved = changes |> Ecto.Changeset.optimistic_lock(:version) |> Repo.update!()

            Audit.record!(current.id, "branding.updated", brand.id, %{
              fields: Map.keys(changes.changes),
              version: saved.version
            })

            {:ok, saved.version}
        end
      end)
    end
  end

  defp logo_fields(:keep), do: {:ok, []}
  defp logo_fields(:remove), do: {:ok, [logo: nil]}

  defp logo_fields(pixels) do
    with {:ok, png} <- Icon.encode(pixels), do: {:ok, [logo: png]}
  end

  def normalize_name(value) when is_binary(value) and byte_size(value) <= 320 do
    name = String.trim(value)

    if String.valid?(name) and String.length(name) in 1..80 and
         not String.match?(name, ~r/[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/u),
       do: {:ok, name},
       else: {:error, :invalid_name}
  end

  def normalize_name(_), do: {:error, :invalid_name}
end
