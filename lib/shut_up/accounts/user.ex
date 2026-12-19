defmodule ShutUp.Accounts.User do
  @moduledoc """
  A registered person. Users sign in with a `username` and a password.
  """

  use ShutUp.Schema

  @username_format ~r/^[a-zA-Z0-9_.-]+$/

  @type t :: %__MODULE__{}

  schema "users" do
    field :first_name, :string
    field :last_name, :string
    field :username, :string
    field :password, :string, virtual: true, redact: true
    field :current_password, :string, virtual: true, redact: true
    field :hashed_password, :string, redact: true
    field :avatar_path, :string

    timestamps()
  end

  @doc """
  Changeset used to register a new user.

  ## Options

    * `:hash_password` - hash the password before storing it. Disable it only
      for live form validation. Defaults to `true`.
    * `:validate_unique` - check username uniqueness against the database.
      Disable it for live form validation. Defaults to `true`.
  """
  @spec registration_changeset(t(), map(), keyword()) :: Ecto.Changeset.t()
  def registration_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:first_name, :last_name, :username, :password, :avatar_path])
    |> validate_names()
    |> validate_username(opts)
    |> validate_confirmation(:password, message: "does not match password")
    |> validate_password(opts)
  end

  @doc """
  Changeset used to edit the profile (names, username and avatar).
  """
  @spec profile_changeset(t(), map(), keyword()) :: Ecto.Changeset.t()
  def profile_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:first_name, :last_name, :username, :avatar_path])
    |> validate_names()
    |> validate_username(opts)
  end

  @doc """
  Changeset used to change the password. The current password must be given
  as `:current_password` and must match the stored hash.

  Accepts the same `:hash_password` option as `registration_changeset/3`.
  """
  @spec password_changeset(t(), map(), keyword()) :: Ecto.Changeset.t()
  def password_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:current_password, :password])
    |> validate_required([:current_password])
    |> validate_current_password()
    |> validate_confirmation(:password, message: "does not match password")
    |> validate_password(opts)
  end

  @doc """
  Verifies a password. Runs a dummy hash when there is no user, so response
  time does not reveal whether a username exists.
  """
  @spec valid_password?(t() | nil, String.t()) :: boolean()
  def valid_password?(%__MODULE__{hashed_password: hash}, password)
      when is_binary(hash) and byte_size(password) > 0 do
    Bcrypt.verify_pass(password, hash)
  end

  def valid_password?(_user, _password) do
    Bcrypt.no_user_verify()
    false
  end

  @doc "The user's display name."
  @spec full_name(t()) :: String.t()
  def full_name(%__MODULE__{first_name: first, last_name: last}), do: "#{first} #{last}"

  # A cleared field arrives as a `nil` change: leave it for `validate_required`.
  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(value), do: value

  defp validate_current_password(changeset) do
    current = get_change(changeset, :current_password)

    cond do
      is_nil(current) -> changeset
      valid_password?(changeset.data, current) -> changeset
      true -> add_error(changeset, :current_password, "is not valid")
    end
  end

  defp validate_names(changeset) do
    changeset
    |> update_change(:first_name, &trim/1)
    |> update_change(:last_name, &trim/1)
    |> validate_required([:first_name, :last_name])
    |> validate_length(:first_name, max: 50)
    |> validate_length(:last_name, max: 50)
  end

  defp validate_username(changeset, opts) do
    changeset =
      changeset
      |> validate_required([:username])
      |> validate_length(:username, min: 3, max: 20)
      |> validate_format(:username, @username_format,
        message: "may only contain letters, digits, dots, dashes and underscores"
      )

    if Keyword.get(opts, :validate_unique, true) do
      changeset
      |> unsafe_validate_unique(:username, ShutUp.Repo)
      |> unique_constraint(:username)
    else
      changeset
    end
  end

  defp validate_password(changeset, opts) do
    changeset
    |> validate_required([:password])
    |> validate_length(:password, min: 8, max: 72)
    |> maybe_hash_password(opts)
  end

  defp maybe_hash_password(changeset, opts) do
    password = get_change(changeset, :password)

    if Keyword.get(opts, :hash_password, true) && password && changeset.valid? do
      changeset
      |> validate_length(:password, max: 72, count: :bytes)
      |> put_change(:hashed_password, Bcrypt.hash_pwd_salt(password))
      |> delete_change(:password)
    else
      changeset
    end
  end
end
