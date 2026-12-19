defmodule ShutUpWeb.UserLive.RegistrationTest do
  # Not async: one test inspects the shared uploads directory.
  use ShutUpWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import ShutUp.AccountsFixtures

  alias ShutUp.Accounts
  alias ShutUp.Media

  @png <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A, "pixels">>

  defp valid_params(overrides \\ %{}) do
    Map.merge(
      %{
        first_name: "Grace",
        last_name: "Hopper",
        username: unique_username(),
        password: valid_user_password(),
        password_confirmation: valid_user_password()
      },
      overrides
    )
  end

  describe "registration page" do
    test "renders the form", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/users/register")

      assert html =~ "Sign up"
      assert html =~ "First name"
      assert html =~ "Confirm password"
    end

    test "redirects a user who is already logged in", %{conn: conn} do
      conn = log_in_user(conn, user_fixture())

      assert {:error, {:redirect, %{to: "/"}}} = live(conn, ~p"/users/register")
    end

    test "validates while typing", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/register")

      html =
        lv
        |> form("#registration_form",
          user: %{username: "a b", password: "short", password_confirmation: "other"}
        )
        |> render_change()

      assert html =~ "should be at least 8 character(s)"
      assert html =~ "may only contain letters"
      assert html =~ "does not match password"
    end
  end

  describe "creating an account" do
    test "creates the user and logs them in", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/register")
      params = valid_params()

      form = form(lv, "#registration_form", user: params)
      render_submit(form)
      conn = follow_trigger_action(form, conn)

      assert redirected_to(conn) == ~p"/"

      assert %{first_name: "Grace"} =
               Accounts.get_user_by_username_and_password(params.username, params.password)
    end

    test "shows an error when the username is taken", %{conn: conn} do
      existing = user_fixture()
      {:ok, lv, _html} = live(conn, ~p"/users/register")

      html =
        lv
        |> form("#registration_form", user: valid_params(%{username: existing.username}))
        |> render_submit()

      assert html =~ "has already been taken"
    end

    test "stores the uploaded picture as the avatar", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/register")
      params = valid_params()

      avatar =
        file_input(lv, "#registration_form", :avatar, [
          %{name: "me.png", content: @png, type: "image/png"}
        ])

      render_upload(avatar, "me.png")

      lv |> form("#registration_form", user: params) |> render_submit()

      user = Accounts.get_user_by_username_and_password(params.username, params.password)
      assert "avatars/" <> _ = user.avatar_path
      assert File.exists?(Path.join(Media.root_dir(), user.avatar_path))
      Media.delete(user.avatar_path)
    end

    test "rejects a file that is not a picture", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/users/register")

      avatar =
        file_input(lv, "#registration_form", :avatar, [
          %{name: "evil.exe", content: "MZ", type: "application/x-msdownload"}
        ])

      assert {:error, [[_ref, :not_accepted]]} = render_upload(avatar, "evil.exe")
    end

    test "removes the stored picture when the account is rejected", %{conn: conn} do
      existing = user_fixture()
      File.rm_rf!(Path.join(Media.root_dir(), "avatars"))
      {:ok, lv, _html} = live(conn, ~p"/users/register")

      avatar =
        file_input(lv, "#registration_form", :avatar, [
          %{name: "me.png", content: @png, type: "image/png"}
        ])

      render_upload(avatar, "me.png")

      lv
      |> form("#registration_form", user: valid_params(%{username: existing.username}))
      |> render_submit()

      assert Path.wildcard(Path.join(Media.root_dir(), "avatars/*")) == []
    end
  end
end
