defmodule ShutUp.Social.Friendship do
  @moduledoc """
  A mutual friendship between two users, which is also their conversation.

  A pair is stored once, with the smaller id in `user_a_id`
  (see `ordered_pair/2`).
  """

  use ShutUp.Schema

  alias ShutUp.Accounts.User

  @type t :: %__MODULE__{}

  schema "friendships" do
    belongs_to :user_a, User
    belongs_to :user_b, User

    timestamps()
  end

  @doc "Builds the changeset for a friendship between two user ids, in canonical order."
  @spec changeset(Ecto.UUID.t(), Ecto.UUID.t()) :: Ecto.Changeset.t()
  def changeset(first_id, second_id) do
    {user_a_id, user_b_id} = ordered_pair(first_id, second_id)

    %__MODULE__{}
    |> cast(%{user_a_id: user_a_id, user_b_id: user_b_id}, [:user_a_id, :user_b_id])
    |> validate_required([:user_a_id, :user_b_id])
    |> check_constraint(:user_b_id, name: :ordered_pair)
    |> unique_constraint([:user_a_id, :user_b_id])
  end

  @doc "Orders two user ids the way the database stores them."
  @spec ordered_pair(Ecto.UUID.t(), Ecto.UUID.t()) :: {Ecto.UUID.t(), Ecto.UUID.t()}
  def ordered_pair(first_id, second_id) when first_id <= second_id, do: {first_id, second_id}
  def ordered_pair(first_id, second_id), do: {second_id, first_id}

  @doc "Whether `user_id` is one of the two participants."
  @spec participant?(t(), Ecto.UUID.t()) :: boolean()
  def participant?(%__MODULE__{user_a_id: a, user_b_id: b}, user_id), do: user_id in [a, b]

  @doc "The participant that is not `user_id`. Requires the users to be preloaded."
  @spec friend_of(t(), Ecto.UUID.t()) :: User.t()
  def friend_of(%__MODULE__{user_a_id: user_id, user_b: friend}, user_id), do: friend
  def friend_of(%__MODULE__{user_b_id: user_id, user_a: friend}, user_id), do: friend
end
