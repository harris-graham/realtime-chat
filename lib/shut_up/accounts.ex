defmodule ShutUp.Accounts do
  @moduledoc """
  Registration, authentication, sessions and profile management.
  """

  use Boundary, deps: [ShutUp.Media, ShutUp.Repo, ShutUp.Schema], exports: [User, Scope]

  import Ecto.Query, warn: false

  alias ShutUp.Accounts.{Scope, User, UserToken}
  alias ShutUp.Media
  alias ShutUp.Repo

  ## Lookups

  @doc "Gets a user by id, or `nil`."
  @spec get_user(Ecto.UUID.t()) :: User.t() | nil
  def get_user(id), do: Repo.get(User, id)

  @doc "Gets a user by username and password, or `nil` when they don't match."
  @spec get_user_by_username_and_password(String.t(), String.t()) :: User.t() | nil
  def get_user_by_username_and_password(username, password)
      when is_binary(username) and is_binary(password) do
    user = Repo.get_by(User, username: username)
    if User.valid_password?(user, password), do: user
  end

  ## Registration

  @doc "Registers a user."
  @spec register_user(map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def register_user(attrs) do
    %User{}
    |> User.registration_changeset(attrs)
    |> Repo.insert()
  end

  @doc "Changeset for the registration form (no hashing, no database check)."
  @spec change_registration(User.t(), map()) :: Ecto.Changeset.t()
  def change_registration(%User{} = user, attrs \\ %{}) do
    User.registration_changeset(user, attrs, hash_password: false, validate_unique: false)
  end

  ## Profile

  @doc "Changeset for the profile form."
  @spec change_profile(Scope.t(), map()) :: Ecto.Changeset.t()
  def change_profile(%Scope{user: user}, attrs \\ %{}) do
    User.profile_changeset(user, attrs, validate_unique: false)
  end

  @doc """
  Updates the profile of the scope's user. When the avatar changes, the old
  file is removed.
  """
  @spec update_profile(Scope.t(), map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def update_profile(%Scope{user: user}, attrs) do
    with {:ok, updated} <- user |> User.profile_changeset(attrs) |> Repo.update() do
      if updated.avatar_path != user.avatar_path, do: Media.delete(user.avatar_path)
      {:ok, updated}
    end
  end

  ## Password

  @doc "Changeset for the password form (no hashing)."
  @spec change_password(Scope.t(), map()) :: Ecto.Changeset.t()
  def change_password(%Scope{user: user}, attrs \\ %{}) do
    User.password_changeset(user, attrs, hash_password: false)
  end

  @doc """
  Changes the password of the scope's user. The current password is required.

  All sessions are revoked; the expired tokens are returned so that their live
  connections can be disconnected.
  """
  @spec update_password(Scope.t(), map()) ::
          {:ok, {User.t(), [UserToken.t()]}} | {:error, Ecto.Changeset.t()}
  def update_password(%Scope{user: user}, attrs) do
    changeset = User.password_changeset(user, attrs)

    Repo.transact(fn ->
      with {:ok, updated} <- Repo.update(changeset) do
        expired = user |> UserToken.by_user_query() |> Repo.all()
        {_count, _rows} = user |> UserToken.by_user_query() |> Repo.delete_all()
        {:ok, {updated, expired}}
      end
    end)
  end

  ## Sessions

  @doc "Generates and stores a session token for `user`."
  @spec generate_user_session_token(User.t()) :: binary()
  def generate_user_session_token(%User{} = user) do
    {token, user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  @doc "Returns `{user, token_inserted_at}` for a valid session token, or `nil`."
  @spec get_user_by_session_token(binary()) :: {User.t(), DateTime.t()} | nil
  def get_user_by_session_token(token) do
    token |> UserToken.verify_session_token_query() |> Repo.one()
  end

  @doc "Deletes a session token (logout)."
  @spec delete_user_session_token(binary()) :: :ok
  def delete_user_session_token(token) do
    {_count, _rows} =
      token |> UserToken.by_token_and_context_query("session") |> Repo.delete_all()

    :ok
  end
end
