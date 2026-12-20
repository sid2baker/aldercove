defmodule Aldercove.Scanning.Scanner do
  use Ash.Policy.SimpleCheck
  def describe(_), do: "configured upload-only scanner"

  def match?({:scanner, token}, _, _) when is_binary(token) do
    key = Application.get_env(:aldercove, :scanner_token)
    is_binary(key) and byte_size(key) >= 32 and Plug.Crypto.secure_compare(key, token)
  end

  def match?(_, _, _), do: false
end

defmodule Aldercove.Scanning do
  use Ash.Domain, otp_app: :aldercove, extensions: [AshJido]
  require Ash.Query
  alias Aldercove.Scanning.Document

  resources do
    resource Document do
      define :recognize, action: :recognize, args: [:id, :page, :rect]
      define :inbox, action: :inbox
      define :save_review, action: :save_review, args: [:lines]
    end
  end

  jido do
    expose(:recognize)
  end

  def receive_file(name, bytes, actor) do
    with {:ok, doc} <-
           Ash.create(Document, %{name: name, bytes: bytes}, action: :receive, actor: actor),
         do: {:ok, doc.id}
  end

  def fetch(id, token, field) when field in [:transcript, :original] do
    Document
    |> Ash.Query.ensure_selected([field])
    |> Ash.Query.filter(id: id)
    |> Ash.read_one(actor: token)
  end
end
