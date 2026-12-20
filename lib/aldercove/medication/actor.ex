defmodule Aldercove.Medication.Actor do
  @moduledoc "The browser holds a token. AshJido resolves a reference to a Session only."
  use Ash.Policy.SimpleCheck
  def describe(opts), do: "medication action for #{opts[:kind]}"

  def match?(actor, _, opts) do
    case opts[:kind] do
      :reviewer -> is_binary(actor)
      :agent -> is_struct(actor, Aldercove.Session)
    end
  end
end
