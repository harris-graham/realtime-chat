defmodule ShutUp.Chat do
  @moduledoc """
  Messages exchanged between two friends.

  Only the two participants of a friendship can read or write its messages;
  that rule is enforced here, not in the web layer.

  Each new message is broadcast to both participants as
  `{:message_created, %Message{}}`.
  """

  use Boundary,
    deps: [ShutUp.Accounts, ShutUp.Social, ShutUp.Realtime, ShutUp.Repo, ShutUp.Schema],
    exports: [Message]

  import Ecto.Query

  alias ShutUp.Accounts.Scope
  alias ShutUp.Chat.Message
  alias ShutUp.Realtime
  alias ShutUp.Repo
  alias ShutUp.Social

  @default_limit 100

  @doc """
  The most recent messages of a conversation, oldest first.

  ## Options

    * `:limit` - how many messages to return. Defaults to #{@default_limit}.
  """
  @spec list_messages(Scope.t(), Ecto.UUID.t(), keyword()) ::
          {:ok, [Message.t()]} | {:error, :not_found}
  def list_messages(%Scope{} = scope, friendship_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, @default_limit)

    with {:ok, friendship} <- Social.get_friendship(scope, friendship_id) do
      messages =
        Repo.all(
          from m in Message,
            where: m.friendship_id == ^friendship.id,
            order_by: [desc: m.inserted_at, desc: m.id],
            limit: ^limit
        )

      {:ok, Enum.reverse(messages)}
    end
  end

  @doc """
  Sends a message from the scope's user in the given conversation.

  `attrs` may contain `:body` and/or `:image_path` (a path already returned by
  `ShutUp.Media.store_image/2`).
  """
  @spec send_message(Scope.t(), Ecto.UUID.t(), map()) ::
          {:ok, Message.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def send_message(%Scope{user: user} = scope, friendship_id, attrs) do
    with {:ok, friendship} <- Social.get_friendship(scope, friendship_id),
         {:ok, message} <-
           %Message{friendship_id: friendship.id, sender_id: user.id}
           |> Message.changeset(attrs)
           |> Repo.insert() do
      Realtime.broadcast(
        [friendship.user_a_id, friendship.user_b_id],
        {:message_created, message}
      )

      {:ok, message}
    end
  end

  @doc "Changeset for the composer form, used for live validation only."
  @spec change_message(map()) :: Ecto.Changeset.t()
  def change_message(attrs \\ %{}) do
    Message.changeset(%Message{}, attrs)
  end
end
