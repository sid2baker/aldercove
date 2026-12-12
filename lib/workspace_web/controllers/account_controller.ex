defmodule WorkspaceWeb.AccountController do
  use WorkspaceWeb, :controller
  require Logger
  alias Workspace.Accounts

  def home(%{assigns: %{current_user: nil}} = conn, _) do
    redirect(conn, to: if(Accounts.setup_required?(), do: ~p"/setup", else: ~p"/login"))
  end

  def home(conn, _) do
    case conn.assigns.modules do
      [%{path: path} | _] -> redirect(conn, to: path)
      [] -> WorkspaceWeb.Authorization.deny(conn)
    end
  end

  def login(conn, _), do: render(conn, :login, page_title: "Anmelden")

  def authenticate(conn, params) do
    case Accounts.log_in(params["email"], params["password"]) do
      {:ok, {user, token}} ->
        Logger.info("Signed in", event: "session.created", user_id: user.id)
        conn |> clear_login() |> put_session(:token, token) |> redirect(to: ~p"/")

      {:error, :invalid_credentials} ->
        Logger.warning("Sign-in rejected", event: "session.rejected")

        conn
        |> put_status(422)
        |> put_flash(:error, "E-Mail-Adresse oder Passwort stimmt nicht.")
        |> login(%{})
    end
  end

  def logout(conn, _) do
    conn |> clear_login() |> redirect(to: ~p"/login")
  end

  def change_email(conn, params), do: change_credentials(conn, :email, params)
  def change_password(conn, params), do: change_credentials(conn, :password, params)

  defp change_credentials(conn, field, params) do
    token = get_session(conn, :token)

    case Accounts.change_credentials(conn.assigns.current_user, token, field, params) do
      {:ok, replacement} ->
        conn
        |> renew_session()
        |> put_session(:token, replacement)
        |> put_flash(:info, "Zugangsdaten geändert. Andere Sitzungen wurden beendet.")
        |> redirect(to: ~p"/account")

      {:error, reason} ->
        Logger.warning("Profile change rejected", event: "account.#{field}_rejected")

        conn
        |> put_flash(:error, error_message(:profile, reason))
        |> redirect(to: ~p"/account")
    end
  end

  def setup(conn, _), do: activation_form(conn, :setup)
  def register(conn, _), do: activation_form(conn, :register)
  def reset(conn, _), do: activation_form(conn, :reset)
  def recover(conn, _), do: activation_form(conn, :recover)

  defp activation_form(conn, mode, params \\ %{}, reason \\ nil) do
    if mode == :setup and not Accounts.setup_required?() do
      conn |> put_status(if(reason, do: 303, else: 302)) |> redirect(to: ~p"/login")
    else
      {path, title} =
        case mode do
          :setup -> {~p"/setup", "Admin-Konto einrichten"}
          :register -> {~p"/register", "Konto aktivieren"}
          :reset -> {~p"/reset", "Admin-Passwort zurücksetzen"}
          :recover -> {~p"/recover", "Passwort zurücksetzen"}
        end

      # The browser already removed the fragment. Keep a well-formed code
      # only in this response so a corrected submission can reuse it.
      code = params["code"]

      retry =
        if is_binary(code) and Regex.match?(~r/\A[A-Za-z0-9_-]{43}\z/, code) and
             not (reason == :invalid_code and mode == :setup),
           do: code

      conn =
        if reason,
          do: conn |> put_status(422) |> put_flash(:error, error_message(mode, reason)),
          else: conn

      render(conn, :activate,
        mode: mode,
        action: path,
        page_title: title,
        code: retry,
        email: Accounts.User.normalize_email(params["email"])
      )
    end
  end

  def activate_admin(conn, params), do: activate(conn, :setup, params)
  def activate_user(conn, params), do: activate(conn, :register, params)
  def recover_password(conn, params), do: activate(conn, :recover, params)
  def reset_password(conn, params), do: activate(conn, :reset, params)

  defp activate(conn, action, params) do
    case Accounts.set_password(action, params) do
      {:ok, _id} ->
        conn
        |> clear_login()
        |> put_flash(:info, "Passwort gespeichert. Du kannst dich jetzt anmelden.")
        |> redirect(to: ~p"/login")

      {:error, reason} ->
        Logger.warning("Activation rejected", event: "account.#{action}_rejected")
        activation_form(conn, action, params, reason)
    end
  end

  defp error_message(_, :invalid_email), do: "Gib eine gültige E-Mail-Adresse ein."
  defp error_message(_, :invalid_password), do: "Wähle ein Passwort mit 12 bis 128 Zeichen."
  defp error_message(_, :mismatch), do: "Die Passwörter stimmen nicht überein."
  defp error_message(:profile, :invalid_credentials), do: "Das aktuelle Passwort stimmt nicht."
  defp error_message(:profile, :already_exists), do: "Diese E-Mail-Adresse ist nicht verfügbar."
  defp error_message(:profile, :unchanged), do: "Die neuen Angaben sind unverändert."
  defp error_message(:profile, _), do: "Bitte lade dein Profil neu."

  defp error_message(:setup, :invalid_code),
    do: "Der Einrichtungslink ist ungültig oder abgelaufen. Erzeuge einen neuen Link."

  defp error_message(_, :invalid_code),
    do: "Der Code ist abgelaufen, ungültig oder passt nicht zur E-Mail-Adresse."

  defp clear_login(conn) do
    Accounts.log_out(get_session(conn, :token))
    renew_session(conn)
  end

  defp renew_session(conn) do
    Plug.CSRFProtection.delete_csrf_token()
    conn |> configure_session(renew: true) |> clear_session()
  end
end
