defmodule ShutUpWeb.UserSessionControllerTest do
  use ShutUpWeb.ConnCase, async: true

  import ShutUp.AccountsFixtures

  alias ShutUp.Accounts

  setup do
    %{user: user_fixture()}
  end

  describe "POST /users/log-in" do
    test "logs the user in and goes to the chat", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/users/log-in", %{
          "user" => %{"username" => user.username, "password" => valid_user_password()}
        })

      assert token = get_session(conn, :user_token)
      assert {%{id: id}, _inserted_at} = Accounts.get_user_by_session_token(token)
      assert id == user.id
      assert redirected_to(conn) == ~p"/"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Welcome back!"
    end

    test "writes a remember-me cookie when asked to", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/users/log-in", %{
          "user" => %{
            "username" => user.username,
            "password" => valid_user_password(),
            "remember_me" => "true"
          }
        })

      assert conn.resp_cookies["_shut_up_web_user_remember_me"]
      assert redirected_to(conn) == ~p"/"
    end

    test "goes back to the page that required the login", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(user_return_to: "/users/settings")
        |> post(~p"/users/log-in", %{
          "user" => %{"username" => user.username, "password" => valid_user_password()}
        })

      assert redirected_to(conn) == "/users/settings"
    end

    test "redirects back with an error for bad credentials", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/users/log-in", %{
          "user" => %{"username" => user.username, "password" => "wrong password"}
        })

      assert redirected_to(conn) == ~p"/users/log-in"
      assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Invalid username or password"
      assert Phoenix.Flash.get(conn.assigns.flash, :username) == user.username
      refute get_session(conn, :user_token)
    end

    test "does not reveal whether the username exists", %{conn: conn} do
      conn =
        post(conn, ~p"/users/log-in", %{
          "user" => %{"username" => "nobody", "password" => "whatever it is"}
        })

      assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Invalid username or password"
    end

    test "survives malformed params", %{conn: conn} do
      conn = post(conn, ~p"/users/log-in", %{"user" => %{"username" => ["a"], "password" => %{}}})

      assert redirected_to(conn) == ~p"/users/log-in"
      conn = post(build_conn(), ~p"/users/log-in", %{})
      assert redirected_to(conn) == ~p"/users/log-in"
    end
  end

  describe "DELETE /users/log-out" do
    test "logs the user out and revokes the token", %{conn: conn, user: user} do
      token_conn = log_in_user(conn, user)
      token = get_session(token_conn, :user_token)

      conn = delete(token_conn, ~p"/users/log-out")

      assert redirected_to(conn) == ~p"/"
      refute get_session(conn, :user_token)
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Logged out successfully"
      refute Accounts.get_user_by_session_token(token)
    end

    test "works when nobody is logged in", %{conn: conn} do
      conn = delete(conn, ~p"/users/log-out")

      assert redirected_to(conn) == ~p"/"
      refute get_session(conn, :user_token)
    end
  end
end
