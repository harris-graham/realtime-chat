defmodule ShutUpWeb.UserLive.SettingsTest do
  use ShutUpWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import ShutUp.AccountsFixtures

  alias ShutUp.Accounts
  alias ShutUp.Media

  @png <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A, "pixels">>

  describe "access" do
    test "requires a logged-in user", %{conn: conn} do
      assert {:error, {:redirect, %{to: "/users/log-in", flash: flash}}} =
               live(conn, ~p"/users/settings")

      assert flash["error"] == "You must log in to access this page."
    end
  end

  describe "profile form" do
    setup :register_and_log_in_user

    test "shows the current values", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(conn, ~p"/users/settings")

      assert has_element?(lv, "#profile_form input[value='#{user.first_name}']")
      assert has_element?(lv, "#profile_form input[value='#{user.username}']")
    end

    test "validates while typing", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/settings")

      html =
        lv
        |> form("#profile_form", profile: %{first_name: "", username: "a b"})
        |> render_change()

      assert html =~ "can&#39;t be blank"
      assert html =~ "may only contain letters"
    end

    test "saves the changes and refreshes the header", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(conn, ~p"/users/settings")

      html =
        lv
        |> form("#profile_form",
          profile: %{first_name: "Grace", last_name: "Hopper", username: "grace.hopper"}
        )
        |> render_submit()

      assert html =~ "Profile updated."
      assert %{first_name: "Grace", username: "grace.hopper"} = Accounts.get_user(user.id)
      assert html =~ "Grace Hopper"
    end

    test "refuses a username that belongs to somebody else", %{conn: conn} do
      other = user_fixture()
      {:ok, lv, _html} = live(conn, ~p"/users/settings")

      html = lv |> form("#profile_form", profile: %{username: other.username}) |> render_submit()

      assert html =~ "has already been taken"
    end

    test "stores a new picture", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(conn, ~p"/users/settings")

      avatar =
        file_input(lv, "#profile_form", :avatar, [
          %{name: "me.png", content: @png, type: "image/png"}
        ])

      render_upload(avatar, "me.png")
      lv |> form("#profile_form") |> render_submit()

      updated = Accounts.get_user(user.id)
      assert "avatars/" <> _ = updated.avatar_path
      assert File.exists?(Path.join(Media.root_dir(), updated.avatar_path))
      Media.delete(updated.avatar_path)
    end
  end

  describe "password form" do
    setup :register_and_log_in_user

    test "refuses a wrong current password", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/settings")

      html =
        lv
        |> form("#password_form",
          password: %{
            current_password: "wrong",
            password: "a brand new password",
            password_confirmation: "a brand new password"
          }
        )
        |> render_submit()

      assert html =~ "is not valid"
    end

    test "validates the new password while typing", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/settings")

      html =
        lv
        |> form("#password_form",
          password: %{password: "short", password_confirmation: "different"}
        )
        |> render_change()

      assert html =~ "should be at least 8 character(s)"
      assert html =~ "does not match password"
    end

    test "changes the password and asks to log in again", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(conn, ~p"/users/settings")

      result =
        lv
        |> form("#password_form",
          password: %{
            current_password: valid_user_password(),
            password: "a brand new password",
            password_confirmation: "a brand new password"
          }
        )
        |> render_submit()

      assert {:ok, login_conn} = follow_redirect(result, conn, ~p"/users/log-in")

      assert Phoenix.Flash.get(login_conn.assigns.flash, :info) ==
               "Password updated. Please log in again."

      assert Accounts.get_user_by_username_and_password(user.username, "a brand new password")
      refute Accounts.get_user_by_username_and_password(user.username, valid_user_password())
    end
  end
end
