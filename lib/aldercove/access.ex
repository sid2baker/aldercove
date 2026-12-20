defmodule Aldercove.Access do
  use Ash.Domain, otp_app: :aldercove, extensions: [MishkaGervaz.Domain]

  mishka_gervaz do
    table do
      actions do
        read :browse
        get(:read)
      end

      pagination do
        type :load_more
        page_size(20)
      end
    end
  end

  resources do
    resource Aldercove.Account
    resource Aldercove.Session
    resource Aldercove.Role
    resource Aldercove.Event
    resource Aldercove.Brand
  end
end
