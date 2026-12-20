defmodule Aldercove.Repo do
  use AshSqlite.Repo, otp_app: :aldercove
  @impl true
  def write_transactions?, do: true
  @impl true
  def min_sqlite_version, do: Version.parse!("3.40.0")
end

defmodule Aldercove.Application do
  use Application

  def start(_, _) do
    :ets.new(Aldercove.Medication.Progress, [:named_table, :public, :set])
    :ets.new(:login_attempts, [:named_table, :public])

    Supervisor.start_link(
      Aldercove.Scanning.OCR.pools() ++
        [
          Aldercove.Repo,
          {Phoenix.PubSub, name: Aldercove.PubSub},
          Aldercove.Scanning.PDFCache,
          Aldercove.AgentSupervisor,
          {Task.Supervisor, name: Aldercove.Extractions},
          Aldercove.Web.Endpoint
        ],
      strategy: :one_for_one
    )
  end
end
