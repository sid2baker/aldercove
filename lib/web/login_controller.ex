defmodule Aldercove.Web.Layout do
  use Phoenix.Component

  for file <- ~w(app.js app.css) do
    path = Path.expand("../../priv/static/#{file}", __DIR__)
    @external_resource path
    digest = :crypto.hash(:sha256, File.read!(path)) |> Base.url_encode64(padding: false)
    defp asset(unquote(file)), do: unquote("/#{file}?vsn=#{digest}")
  end

  # Live navigation keeps the scripts from the original page, even after a restart.
  def stale_script?(%{"_mount_attempts" => _} = params) do
    scripts = Map.get(params, "_track_static", [])

    is_list(scripts) and
      not Enum.any?(scripts, &(is_binary(&1) and String.ends_with?(&1, asset("app.js"))))
  end

  def stale_script?(_), do: false

  def root(assigns) do
    ~H"""
    <!doctype html>
    <html lang={Gettext.get_locale()}>
    <head>
      <meta charset="utf-8"/>
      <meta name="viewport" content="width=device-width, initial-scale=1"/>
      <meta name="csrf-token" content={Plug.CSRFProtection.get_csrf_token()}/>
      <title>Aldercove</title>
      <link rel="icon" href="/mark.svg" type="image/svg+xml"/>
      <link rel="stylesheet" href={asset("app.css")}/>
      <script defer src="/html_assets/phoenix_html.js"></script>
      <script defer src="/phoenix/phoenix.min.js"></script>
      <script defer src="/live_assets/phoenix_live_view.min.js"></script>
      <script defer phx-track-static src={asset("app.js")}></script>
    </head>
    <body><main>{@inner_content}</main></body>
    </html>
    """
  end

  def brand do
    case Ash.read_one!(Aldercove.Brand) do
      nil -> {"Aldercove", 0}
      b -> {Aldercove.Secrets.open(b.name, "brand"), b.version}
    end
  end
end

defmodule Aldercove.Web.LoginController do
  use Phoenix.Controller, formats: [:html], layouts: []
  alias Aldercove.Identity

  def index(conn, _) do
    case Identity.current(get_session(conn, :token)) do
      {:ok, _} -> redirect(conn, to: "/workspace")
      _ -> render(conn, :index, error: false)
    end
  end

  def login(conn, _) do
    with true <- allowed?(conn),
         %{"email" => email, "password" => password} when is_binary(email) and is_binary(password) <-
           conn.body_params,
         {:ok, token} <- Identity.sign_in(email, password) do
      Identity.sign_out(get_session(conn, :token))

      conn
      |> configure_session(renew: true)
      |> put_session(:token, token)
      |> redirect(to: "/workspace")
    else
      _ -> failed(conn)
    end
  end

  def redeem(conn, _) do
    with true <- allowed?(conn),
         %{"email" => email, "password" => password, "code" => code}
         when is_binary(email) and is_binary(password) and is_binary(code) <- conn.body_params,
         {:ok, _} <- Identity.redeem(String.trim(code), email, password) do
      redirect(conn, to: "/")
    else
      _ -> failed(conn)
    end
  end

  def language(conn, params) do
    case Identity.set_language(get_session(conn, :token), params["language"]) do
      {:ok, language} ->
        conn |> put_session(:lang, language) |> redirect(to: "/workspace/settings/profile")

      _ ->
        send_resp(conn, 422, "")
    end
  end

  def profile(conn, _) do
    with true <- allowed?(conn),
         %{"email" => email, "password" => password, "current" => current} when is_binary(email) <-
           conn.body_params,
         {:ok, token} <-
           Identity.change_credentials(get_session(conn, :token), current, email, password) do
      conn
      |> configure_session(renew: true)
      |> put_session(:token, token)
      |> redirect(to: "/workspace")
    else
      _ -> failed(conn)
    end
  end

  def logout(conn, _) do
    Identity.sign_out(get_session(conn, :token))
    conn |> configure_session(drop: true) |> redirect(to: "/")
  end

  defp failed(conn), do: conn |> put_status(422) |> render(:index, error: true)

  defp allowed?(conn) do
    minute = div(System.system_time(:second), 60)
    :ets.select_delete(:login_attempts, [{{{:_, :"$1"}, :_}, [{:<, :"$1", minute}], [true]}])
    key = {conn.remote_ip, minute}
    :ets.update_counter(:login_attempts, key, 1, {key, 0}) <= 12
  end
end

defmodule Aldercove.Web.LoginHTML do
  use Phoenix.Component
  use Gettext, backend: Aldercove.Web.Gettext

  def index(assigns) do
    {name, _} = Aldercove.Web.Layout.brand()
    assigns = Map.put(assigns, :name, name)

    ~H"""
    <nav><a href="/?lang=en">English</a> · <a href="/?lang=de">Deutsch</a></nav>
    <h1>{@name}</h1>
    <p role="alert" :if={@error}>{gettext("Request failed. Check your details or try again later.")}</p>
    <section :for={mode <- [:login,:redeem]}>
      <h2>{if mode == :login, do: gettext("Sign in"), else: gettext("Activate or recover an account")}</h2>
      <.form for={%{}} action={if mode == :login,do: "/login",else: "/redeem"} method="post">
        <label :if={mode == :redeem}>{gettext("One-time code")}<input name="code" autocomplete="off" required/></label>
        <label>{gettext("Email")}<input type="email" name="email" autocomplete="username" required/></label>
        <label>{if mode == :login,do: gettext("Password"),else: gettext("New password (12–128 characters)")}
          <input type="password" name="password" autocomplete={if mode == :login,do: "current-password",else: "new-password"} required/>
        </label>
        <button>{if mode == :login,do: gettext("Sign in"),else: gettext("Set password")}</button>
      </.form>
    </section>
    """
  end
end
