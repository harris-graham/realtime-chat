defmodule ShutUp.Social.Invitation do
  @moduledoc """
  A pending friend request from `sender` to `recipient`.
  """

  use ShutUp.Schema

  alias ShutUp.Accounts.User

  @type t :: %__MODULE__{}

  schema "invitations" do
    belongs_to :sender, User
    belongs_to :recipient, User

    timestamps()
  end

  @doc false
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(invitation, attrs) do
    invitation
    |> cast(attrs, [:sender_id, :recipient_id])
    |> validate_required([:sender_id, :recipient_id])
    |> check_constraint(:recipient_id, name: :sender_differs_from_recipient)
    |> foreign_key_constraint(:recipient_id)
    |> unique_constraint([:sender_id, :recipient_id])
  end
end
