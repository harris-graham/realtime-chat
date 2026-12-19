defmodule ShutUpWeb.UserSessionController do
  @moduledoc """
  Creates and destroys browser sessions. LiveView forms submit here with a
  regular HTTP POST so the session cookie can be written.
  """

  use ShutUpWeb, :controller

  alias ShutUp.Accounts
  alias ShutUpWeb.UserAuth

  def create(conn, %{"user" => %{"username" => username, "password" => password} = user_params})
      when is_binary(username) and is_binary(password) do
    if user = Accounts.get_user_by_username_and_password(username, password) do
      conn
      |> put_flash(:info, gettext("Welcome back!"))
      |> UserAuth.log_in_user(user, user_params)
    else
      # Do not disclose whether the username exists.
      conn
      |> put_flash(:error, gettext("Invalid username or password"))
      |> put_flash(:username, String.slice(username, 0, 20))
      |> redirect(to: ~p"/users/log-in")
    end
  end

  def create(conn, _params) do
    conn
    |> put_flash(:error, gettext("Invalid username or password"))
    |> redirect(to: ~p"/users/log-in")
  end

  def delete(conn, _params) do
    conn
    |> put_flash(:info, gettext("Logged out successfully."))
    |> UserAuth.log_out_user()
  end
end
