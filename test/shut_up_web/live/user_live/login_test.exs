defmodule ShutUpWeb.UserLive.LoginTest do
  use ShutUpWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import ShutUp.AccountsFixtures

  describe "login page" do
    test "renders the form and a link to sign up", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/users/log-in")

      assert html =~ "Log in"
      assert html =~ "Sign up"
    end

    test "redirects a user who is already logged in", %{conn: conn} do
      conn = log_in_user(conn, user_fixture())

      assert {:error, {:redirect, %{to: "/"}}} = live(conn, ~p"/users/log-in")
    end
  end

  describe "logging in" do
    test "works with valid credentials", %{conn: conn} do
      user = user_fixture()
      {:ok, lv, _html} = live(conn, ~p"/users/log-in")

      form =
        form(lv, "#login_form", user: %{username: user.username, password: valid_user_password()})

      conn = submit_form(form, conn)

      assert redirected_to(conn) == ~p"/"
    end

    test "shows an error with bad credentials and keeps the username", %{conn: conn} do
      user = user_fixture()
      {:ok, lv, _html} = live(conn, ~p"/users/log-in")

      form = form(lv, "#login_form", user: %{username: user.username, password: "wrong password"})
      conn = submit_form(form, conn)

      assert redirected_to(conn) == ~p"/users/log-in"

      {:ok, _lv, html} = live(conn, ~p"/users/log-in")
      assert html =~ "Invalid username or password"
      assert html =~ user.username
    end
  end
end
