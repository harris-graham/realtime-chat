defmodule ShutUp.Accounts.UserToken do
  @moduledoc """
  Database-backed session tokens.

  Session tokens are stored (rather than relying only on the signed cookie) so
  that an individual session can be revoked on logout or password change.
  """

  use ShutUp.Schema

  import Ecto.Query

  @rand_size 32
  @session_validity_in_days 14

  @type t :: %__MODULE__{}

  schema "users_tokens" do
    field :token, :binary
    field :context, :string
    belongs_to :user, ShutUp.Accounts.User

    timestamps(updated_at: false)
  end

  @doc "Builds a new session token for `user`. Returns `{raw_token, %UserToken{}}`."
  @spec build_session_token(ShutUp.Accounts.User.t()) :: {binary(), t()}
  def build_session_token(user) do
    token = :crypto.strong_rand_bytes(@rand_size)
    {token, %__MODULE__{token: token, context: "session", user_id: user.id}}
  end

  @doc """
  Query returning `{user, token_inserted_at}` for a valid, unexpired session
  token.
  """
  @spec verify_session_token_query(binary()) :: Ecto.Query.t()
  def verify_session_token_query(token) do
    from token in by_token_and_context_query(token, "session"),
      join: user in assoc(token, :user),
      where: token.inserted_at > ago(@session_validity_in_days, "day"),
      select: {user, token.inserted_at}
  end

  @doc "Query for the tokens of `user` in the given context."
  @spec by_user_query(ShutUp.Accounts.User.t()) :: Ecto.Query.t()
  def by_user_query(user), do: from(t in __MODULE__, where: t.user_id == ^user.id)

  @doc "Query matching one token in one context."
  @spec by_token_and_context_query(binary(), String.t()) :: Ecto.Query.t()
  def by_token_and_context_query(token, context) do
    from t in __MODULE__, where: t.token == ^token and t.context == ^context
  end
end
