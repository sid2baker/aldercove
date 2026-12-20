case Aldercove.Identity.setup() do
  {:ok, code} -> Mix.shell().info("Owner setup code (valid for 15 minutes): #{code}")
  {:error, :closed} -> Mix.shell().info("Owner already active.")
  {:error, _} -> Mix.raise("Could not issue the owner setup code.")
end
