defmodule WorkspaceWeb.ErrorTest do
  use ExUnit.Case, async: true

  alias WorkspaceWeb.{ErrorHTML, ErrorJSON}

  test "HTML and JSON errors return the same public message" do
    for {status, message} <- [{"404", "Not Found"}, {"500", "Internal Server Error"}] do
      assert Phoenix.Template.render_to_string(ErrorHTML, status, "html", []) == message
      assert ErrorJSON.render(status <> ".json", %{}) == %{errors: %{detail: message}}
    end
  end
end
