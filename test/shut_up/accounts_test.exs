defmodule ShutUp.AccountsTest do
  use ShutUp.DataCase, async: true

  import ShutUp.AccountsFixtures

  alias ShutUp.Accounts
  alias ShutUp.Accounts.{Scope, User, UserToken}
  alias ShutUp.Media
  alias ShutUp.MediaFixtures

  describe "register_user/1" do
    test "registers a user and stores a hashed password" do
      attrs = valid_user_attributes()

      assert {:ok, %User{} = user} = Accounts.register_user(attrs)
      assert user.username == attrs.username
      assert user.hashed_password != attrs.password
      assert is_nil(user.password)
    end

    test "requires names, username and password" do
      {:error, changeset} = Accounts.register_user(%{})

      assert %{
               first_name: ["can't be blank"],
               last_name: ["can't be blank"],
               username: ["can't be blank"],
               password: ["can't be blank"]
             } = errors_on(changeset)
    end

    test "validates the username format and length" do
      {:error, too_short} = Accounts.register_user(valid_user_attributes(%{username: "ab"}))
      assert "should be at least 3 character(s)" in errors_on(too_short).username

      {:error, too_long} =
        Accounts.register_user(valid_user_attributes(%{username: String.duplicate("a", 21)}))

      assert "should be at most 20 character(s)" in errors_on(too_long).username

      {:error, bad_chars} =
        Accounts.register_user(valid_user_attributes(%{username: "no spaces"}))

      assert errors_on(bad_chars).username != []
    end

    test "validates the password length" do
      {:error, short} = Accounts.register_user(valid_user_attributes(%{password: "short"}))
      assert "should be at least 8 character(s)" in errors_on(short).password

      {:error, long} =
        Accounts.register_user(valid_user_attributes(%{password: String.duplicate("a", 73)}))

      assert "should be at most 72 character(s)" in errors_on(long).password
    end

    test "requires the confirmation to match when given" do
      attrs = valid_user_attributes(%{password_confirmation: "something else"})

      {:error, changeset} = Accounts.register_user(attrs)
      assert "does not match password" in errors_on(changeset).password_confirmation
    end

    test "usernames are unique regardless of case" do
      user = user_fixture()

      {:error, changeset} =
        Accounts.register_user(valid_user_attributes(%{username: user.username}))

      assert "has already been taken" in errors_on(changeset).username

      {:error, upper} =
        Accounts.register_user(valid_user_attributes(%{username: String.upcase(user.username)}))

      assert "has already been taken" in errors_on(upper).username
    end
  end

  describe "get_user_by_username_and_password/2" do
    test "returns the user for valid credentials" do
      user = user_fixture()

      assert %User{id: id} =
               Accounts.get_user_by_username_and_password(user.username, valid_user_password())

      assert id == user.id
    end

    test "is case-insensitive on the username" do
      user = user_fixture()

      assert Accounts.get_user_by_username_and_password(
               String.upcase(user.username),
               valid_user_password()
             )
    end

    test "returns nil for a wrong password or an unknown username" do
      user = user_fixture()

      refute Accounts.get_user_by_username_and_password(user.username, "wrong password")
      refute Accounts.get_user_by_username_and_password("nobody", valid_user_password())
    end
  end

  describe "update_profile/2" do
    test "updates names and username of the scope's user" do
      user = user_fixture()

      assert {:ok, updated} =
               Accounts.update_profile(user_scope_fixture(user), %{
                 "first_name" => "Grace",
                 "last_name" => "Hopper",
                 "username" => "grace.hopper"
               })

      assert %{first_name: "Grace", last_name: "Hopper", username: "grace.hopper"} = updated
    end

    test "rejects a username that is already taken" do
      other = user_fixture()
      scope = user_scope_fixture()

      {:error, changeset} = Accounts.update_profile(scope, %{"username" => other.username})
      assert "has already been taken" in errors_on(changeset).username
    end

    test "removes the previous avatar file when it is replaced" do
      {:ok, old_path} = Media.store_image(MediaFixtures.png_file_fixture(), :avatar)
      {:ok, new_path} = Media.store_image(MediaFixtures.jpeg_file_fixture(), :avatar)
      user = user_fixture(%{avatar_path: old_path})

      assert {:ok, %User{avatar_path: ^new_path}} =
               Accounts.update_profile(user_scope_fixture(user), %{"avatar_path" => new_path})

      refute File.exists?(Path.join(Media.root_dir(), old_path))
      assert File.exists?(Path.join(Media.root_dir(), new_path))
      Media.delete(new_path)
    end

    test "keeps the avatar file when the update is rejected" do
      {:ok, path} = Media.store_image(MediaFixtures.png_file_fixture(), :avatar)
      user = user_fixture(%{avatar_path: path})

      assert {:error, _changeset} =
               Accounts.update_profile(user_scope_fixture(user), %{
                 "avatar_path" => nil,
                 "first_name" => ""
               })

      assert File.exists?(Path.join(Media.root_dir(), path))
      Media.delete(path)
    end
  end

  describe "update_password/2" do
    test "changes the password when the current one is given" do
      user = user_fixture()
      scope = user_scope_fixture(user)

      assert {:ok, {updated, _expired}} =
               Accounts.update_password(scope, %{
                 "current_password" => valid_user_password(),
                 "password" => "a brand new password",
                 "password_confirmation" => "a brand new password"
               })

      assert Accounts.get_user_by_username_and_password(updated.username, "a brand new password")
      refute Accounts.get_user_by_username_and_password(updated.username, valid_user_password())
    end

    test "requires the correct current password" do
      scope = user_scope_fixture()

      {:error, changeset} =
        Accounts.update_password(scope, %{
          "current_password" => "wrong",
          "password" => "a brand new password"
        })

      assert "is not valid" in errors_on(changeset).current_password
    end

    test "revokes every session and returns the expired tokens" do
      user = user_fixture()
      token = Accounts.generate_user_session_token(user)

      assert {:ok, {_user, expired}} =
               Accounts.update_password(user_scope_fixture(user), %{
                 "current_password" => valid_user_password(),
                 "password" => "a brand new password"
               })

      assert [%UserToken{token: ^token}] = expired
      refute Accounts.get_user_by_session_token(token)
    end
  end

  describe "session tokens" do
    setup do
      %{user: user_fixture()}
    end

    test "generated tokens identify the user", %{user: user} do
      token = Accounts.generate_user_session_token(user)

      assert {%User{id: id}, %DateTime{}} = Accounts.get_user_by_session_token(token)
      assert id == user.id
    end

    test "unknown tokens are rejected" do
      refute Accounts.get_user_by_session_token("not a token")
    end

    test "expired tokens are rejected", %{user: user} do
      token = Accounts.generate_user_session_token(user)
      {1, nil} = offset_user_token(token, -15, :day)

      refute Accounts.get_user_by_session_token(token)
    end

    test "deleting a token logs the session out", %{user: user} do
      token = Accounts.generate_user_session_token(user)

      assert :ok = Accounts.delete_user_session_token(token)
      refute Accounts.get_user_by_session_token(token)
    end
  end

  describe "Scope.for_user/1" do
    test "wraps a user and returns nil when there is none" do
      user = user_fixture()

      assert %Scope{user: ^user} = Scope.for_user(user)
      assert is_nil(Scope.for_user(nil))
    end
  end

  describe "changesets used by forms" do
    test "change_registration/2 does not hash or check the database" do
      user = user_fixture()

      changeset =
        Accounts.change_registration(%User{}, %{
          username: user.username,
          password: "long enough password"
        })

      assert get_change(changeset, :password) == "long enough password"
      refute get_change(changeset, :hashed_password)
      refute Keyword.has_key?(changeset.errors, :username)
    end
  end
end
