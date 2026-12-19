defmodule ShutUp.Social do
  @moduledoc """
  Friend requests, friendships and people suggestions.

  A friendship is also the conversation between its two users: the Chat
  context attaches messages to it.

  Every change is broadcast through `ShutUp.Realtime` once it is committed:

    * `{:invitation_created, %Invitation{}}`
    * `{:invitation_removed, %Invitation{}}` (cancelled or declined)
    * `{:friendship_created, %Friendship{}}`
  """

  use Boundary,
    deps: [ShutUp.Accounts, ShutUp.Realtime, ShutUp.Repo, ShutUp.Schema],
    exports: [Friendship, Invitation]

  import Ecto.Query

  alias Ecto.Multi
  alias ShutUp.Accounts.{Scope, User}
  alias ShutUp.Realtime
  alias ShutUp.Repo
  alias ShutUp.Social.{Friendship, Invitation}

  @type suggestion :: %{user: User.t(), mutual_friends: non_neg_integer()}
  @type invitation_error ::
          :self | :not_found | :already_friends | :already_invited | Ecto.Changeset.t()

  ## Friendships

  @doc "Friendships of the scope's user, oldest first, with both users loaded."
  @spec list_friendships(Scope.t()) :: [Friendship.t()]
  def list_friendships(%Scope{user: user}) do
    Repo.all(
      from f in Friendship,
        where: f.user_a_id == ^user.id or f.user_b_id == ^user.id,
        order_by: [asc: f.inserted_at, asc: f.id],
        preload: [:user_a, :user_b]
    )
  end

  @doc "Fetches a friendship the scope's user takes part in."
  @spec get_friendship(Scope.t(), Ecto.UUID.t()) :: {:ok, Friendship.t()} | {:error, :not_found}
  def get_friendship(%Scope{user: user}, friendship_id) do
    with {:ok, id} <- cast_id(friendship_id) do
      query =
        from f in Friendship,
          where: f.id == ^id and (f.user_a_id == ^user.id or f.user_b_id == ^user.id),
          preload: [:user_a, :user_b]

      case Repo.one(query) do
        nil -> {:error, :not_found}
        friendship -> {:ok, friendship}
      end
    end
  end

  ## Invitations

  @doc "Invitations received by the scope's user, newest first."
  @spec list_received_invitations(Scope.t()) :: [Invitation.t()]
  def list_received_invitations(%Scope{user: user}) do
    Repo.all(
      from i in Invitation,
        where: i.recipient_id == ^user.id,
        order_by: [desc: i.inserted_at],
        preload: [:sender]
    )
  end

  @doc "Invitations sent by the scope's user, newest first."
  @spec list_sent_invitations(Scope.t()) :: [Invitation.t()]
  def list_sent_invitations(%Scope{user: user}) do
    Repo.all(
      from i in Invitation,
        where: i.sender_id == ^user.id,
        order_by: [desc: i.inserted_at],
        preload: [:recipient]
    )
  end

  @doc "Sends a friend request from the scope's user to `recipient_id`."
  @spec send_invitation(Scope.t(), Ecto.UUID.t()) ::
          {:ok, Invitation.t()} | {:error, invitation_error()}
  def send_invitation(%Scope{user: user}, recipient_id) do
    with {:ok, recipient_id} <- cast_id(recipient_id),
         :ok <- ensure_distinct(user.id, recipient_id),
         :ok <- ensure_unconnected(user.id, recipient_id),
         {:ok, invitation} <-
           %Invitation{}
           |> Invitation.changeset(%{sender_id: user.id, recipient_id: recipient_id})
           |> Repo.insert() do
      invitation = Repo.preload(invitation, [:sender, :recipient])
      Realtime.broadcast([user.id, recipient_id], {:invitation_created, invitation})
      {:ok, invitation}
    else
      {:error, %Ecto.Changeset{errors: [recipient_id: {_message, opts}]}} = error ->
        if opts[:constraint] == :foreign, do: {:error, :not_found}, else: error

      other ->
        other
    end
  end

  @doc "Cancels an invitation the scope's user sent."
  @spec cancel_invitation(Scope.t(), Ecto.UUID.t()) ::
          {:ok, Invitation.t()} | {:error, :not_found}
  def cancel_invitation(%Scope{user: user}, invitation_id) do
    remove_invitation(from(i in Invitation, where: i.sender_id == ^user.id), invitation_id)
  end

  @doc "Declines an invitation the scope's user received."
  @spec decline_invitation(Scope.t(), Ecto.UUID.t()) ::
          {:ok, Invitation.t()} | {:error, :not_found}
  def decline_invitation(%Scope{user: user}, invitation_id) do
    remove_invitation(from(i in Invitation, where: i.recipient_id == ^user.id), invitation_id)
  end

  @doc """
  Accepts an invitation the scope's user received. The invitation is replaced
  by a friendship in a single transaction.
  """
  @spec accept_invitation(Scope.t(), Ecto.UUID.t()) ::
          {:ok, Friendship.t()} | {:error, :not_found | Ecto.Changeset.t()}
  def accept_invitation(%Scope{user: user}, invitation_id) do
    Multi.new()
    |> Multi.run(:invitation, fn repo, _changes ->
      fetch_received_invitation(repo, user, invitation_id)
    end)
    |> Multi.delete(:removed, fn %{invitation: invitation} -> invitation end)
    |> Multi.insert(:friendship, fn %{invitation: invitation} ->
      Friendship.changeset(invitation.sender_id, invitation.recipient_id)
    end)
    |> Repo.transaction()
    |> case do
      {:ok, %{friendship: friendship, invitation: invitation}} ->
        friendship = Repo.preload(friendship, [:user_a, :user_b])

        Realtime.broadcast(
          [invitation.sender_id, invitation.recipient_id],
          {:friendship_created, friendship}
        )

        {:ok, friendship}

      {:error, :invitation, :not_found, _changes} ->
        {:error, :not_found}

      {:error, _step, %Ecto.Changeset{} = changeset, _changes} ->
        {:error, changeset}
    end
  end

  ## Suggestions

  @doc """
  People the scope's user could add: everyone except themselves, their friends
  and anyone with a pending invitation in either direction. Ranked by number
  of mutual friends.
  """
  @spec list_suggestions(Scope.t(), pos_integer()) :: [suggestion()]
  def list_suggestions(%Scope{user: user}, limit \\ 50) do
    mutual_counts =
      from edge in subquery(friendship_edges()),
        where: edge.friend_id in subquery(friend_ids_query(user.id)),
        group_by: edge.person_id,
        select: %{person_id: edge.person_id, mutual: count()}

    Repo.all(
      from candidate in User,
        left_join: counts in subquery(mutual_counts),
        on: counts.person_id == candidate.id,
        where:
          candidate.id != ^user.id and candidate.id not in subquery(related_ids_query(user.id)),
        order_by: [desc: coalesce(counts.mutual, 0), asc: candidate.first_name, asc: candidate.id],
        limit: ^limit,
        select: %{user: candidate, mutual_friends: coalesce(counts.mutual, 0)}
    )
  end

  ## Helpers

  defp fetch_received_invitation(repo, user, invitation_id) do
    with {:ok, id} <- cast_id(invitation_id),
         %Invitation{} = invitation <-
           repo.one(from i in Invitation, where: i.id == ^id and i.recipient_id == ^user.id) do
      {:ok, invitation}
    else
      _not_found -> {:error, :not_found}
    end
  end

  defp remove_invitation(scoped_query, invitation_id) do
    with {:ok, id} <- cast_id(invitation_id),
         %Invitation{} = invitation <- Repo.one(from i in scoped_query, where: i.id == ^id) do
      Repo.delete!(invitation)
      invitation = Repo.preload(invitation, [:sender, :recipient])

      Realtime.broadcast(
        [invitation.sender_id, invitation.recipient_id],
        {:invitation_removed, invitation}
      )

      {:ok, invitation}
    else
      _not_found -> {:error, :not_found}
    end
  end

  defp cast_id(id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> {:ok, uuid}
      :error -> {:error, :not_found}
    end
  end

  defp ensure_distinct(user_id, user_id), do: {:error, :self}
  defp ensure_distinct(_user_id, _other_id), do: :ok

  defp ensure_unconnected(user_id, other_id) do
    {user_a_id, user_b_id} = Friendship.ordered_pair(user_id, other_id)

    cond do
      Repo.exists?(
        from f in Friendship, where: f.user_a_id == ^user_a_id and f.user_b_id == ^user_b_id
      ) ->
        {:error, :already_friends}

      Repo.exists?(
        from i in Invitation,
          where:
            (i.sender_id == ^user_id and i.recipient_id == ^other_id) or
                (i.sender_id == ^other_id and i.recipient_id == ^user_id)
      ) ->
        {:error, :already_invited}

      true ->
        :ok
    end
  end

  # Both directions of every friendship, as `%{person_id, friend_id}` rows.
  defp friendship_edges do
    from(f in Friendship, select: %{person_id: f.user_a_id, friend_id: f.user_b_id})
    |> union_all(
      ^from(f in Friendship, select: %{person_id: f.user_b_id, friend_id: f.user_a_id})
    )
  end

  defp friend_ids_query(user_id) do
    from(f in Friendship, where: f.user_a_id == ^user_id, select: f.user_b_id)
    |> union_all(^from(f in Friendship, where: f.user_b_id == ^user_id, select: f.user_a_id))
  end

  # Friends plus everyone linked to the user by a pending invitation.
  defp related_ids_query(user_id) do
    user_id
    |> friend_ids_query()
    |> union_all(^from(i in Invitation, where: i.sender_id == ^user_id, select: i.recipient_id))
    |> union_all(^from(i in Invitation, where: i.recipient_id == ^user_id, select: i.sender_id))
  end
end
