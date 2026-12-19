defmodule ShutUp.Chat.Message do
  @moduledoc """
  A text and/or image message sent inside a friendship.
  """

  use ShutUp.Schema

  alias ShutUp.Accounts.User
  alias ShutUp.Social.Friendship

  @max_body_length 2_000

  @type t :: %__MODULE__{}

  schema "messages" do
    field :body, :string
    field :image_path, :string
    belongs_to :friendship, Friendship
    belongs_to :sender, User

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @doc """
  Changeset for a new message. At least a body or an image is required; a body
  made only of whitespace counts as no body.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(message, attrs) do
    message
    |> cast(attrs, [:body, :image_path])
    |> update_change(:body, &trim/1)
    |> validate_length(:body, max: @max_body_length)
    |> blank_body_to_nil()
    |> validate_body_or_image()
    |> validate_required([:friendship_id, :sender_id])
    |> foreign_key_constraint(:friendship_id)
  end

  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(value), do: value

  defp blank_body_to_nil(changeset) do
    case get_change(changeset, :body) do
      "" -> delete_change(changeset, :body)
      _body -> changeset
    end
  end

  defp validate_body_or_image(changeset) do
    if get_field(changeset, :body) || get_field(changeset, :image_path) do
      changeset
    else
      add_error(changeset, :body, "can't be blank")
    end
  end
end
