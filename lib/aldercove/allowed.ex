defmodule Aldercove.Allowed do
  use Ash.Policy.SimpleCheck
  def describe(opts), do: "current session grants " <> opts[:permission]

  def match?(%{token: token}, context, opts), do: match?(token, context, opts)

  def match?(token, _, opts) do
    case Aldercove.Identity.current(token) do
      {:ok, actor} -> opts[:permission] in actor.grants
      _ -> false
    end
  end
end
