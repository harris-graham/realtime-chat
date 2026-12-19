defmodule ShutUp.SocialTest do
  use ShutUp.DataCase, async: true

  import ShutUp.AccountsFixtures
  import ShutUp.SocialFixtures

  alias ShutUp.Realtime
  alias ShutUp.Social
  alias ShutUp.Social.{Friendship, Invitation}

  setup do
    alice = user_fixture(%{first_name: "Alice"})
    bob = user_fixture(%{first_name: "Bob"})

    %{
      alice: alice,
      bob: bob,
      alice_scope: user_scope_fixture(alice),
      bob_scope: user_scope_fixture(bob)
    }
  end

  describe "send_invitation/2" do
    test "creates an invitation and tells both users", ctx do
      Realtime.subscribe(ctx.bob.id)

      assert {:ok, %Invitation{} = invitation} =
               Social.send_invitation(ctx.alice_scope, ctx.bob.id)

      assert invitation.sender_id == ctx.alice.id
      assert invitation.recipient_id == ctx.bob.id

      assert_receive {:invitation_created, %Invitation{id: id, sender: %{first_name: "Alice"}}}
      assert id == invitation.id
    end

    test "refuses to invite yourself", ctx do
      assert {:error, :self} = Social.send_invitation(ctx.alice_scope, ctx.alice.id)
    end

    test "refuses an unknown or malformed user id", ctx do
      assert {:error, :not_found} = Social.send_invitation(ctx.alice_scope, Ecto.UUID.generate())
      assert {:error, :not_found} = Social.send_invitation(ctx.alice_scope, "not-a-uuid")
    end

    test "refuses a second invitation in either direction", ctx do
      invitation_fixture(ctx.alice, ctx.bob)

      assert {:error, :already_invited} = Social.send_invitation(ctx.alice_scope, ctx.bob.id)
      assert {:error, :already_invited} = Social.send_invitation(ctx.bob_scope, ctx.alice.id)
    end

    test "refuses to invite an existing friend", ctx do
      friendship_fixture(ctx.alice, ctx.bob)

      assert {:error, :already_friends} = Social.send_invitation(ctx.alice_scope, ctx.bob.id)
      assert {:error, :already_friends} = Social.send_invitation(ctx.bob_scope, ctx.alice.id)
    end
  end

  describe "list_received_invitations/1 and list_sent_invitations/1" do
    test "each side sees the invitation with the other user loaded", ctx do
      invitation = invitation_fixture(ctx.alice, ctx.bob)

      assert [%Invitation{id: id, sender: %{id: sender_id}}] =
               Social.list_received_invitations(ctx.bob_scope)

      assert id == invitation.id
      assert sender_id == ctx.alice.id

      assert [%Invitation{id: ^id, recipient: %{id: recipient_id}}] =
               Social.list_sent_invitations(ctx.alice_scope)

      assert recipient_id == ctx.bob.id

      assert [] = Social.list_received_invitations(ctx.alice_scope)
      assert [] = Social.list_sent_invitations(ctx.bob_scope)
    end
  end

  describe "cancel_invitation/2" do
    test "lets the sender cancel and tells the recipient", ctx do
      invitation = invitation_fixture(ctx.alice, ctx.bob)
      Realtime.subscribe(ctx.bob.id)

      assert {:ok, %Invitation{}} = Social.cancel_invitation(ctx.alice_scope, invitation.id)
      assert_receive {:invitation_removed, %Invitation{}}
      assert [] = Social.list_received_invitations(ctx.bob_scope)
    end

    test "does not let the recipient or a stranger cancel", ctx do
      invitation = invitation_fixture(ctx.alice, ctx.bob)
      stranger_scope = user_scope_fixture()

      assert {:error, :not_found} = Social.cancel_invitation(ctx.bob_scope, invitation.id)
      assert {:error, :not_found} = Social.cancel_invitation(stranger_scope, invitation.id)
      assert [_still_there] = Social.list_sent_invitations(ctx.alice_scope)
    end

    test "returns not_found for a malformed id", ctx do
      assert {:error, :not_found} = Social.cancel_invitation(ctx.alice_scope, "nope")
    end
  end

  describe "decline_invitation/2" do
    test "lets the recipient decline and tells the sender", ctx do
      invitation = invitation_fixture(ctx.alice, ctx.bob)
      Realtime.subscribe(ctx.alice.id)

      assert {:ok, %Invitation{}} = Social.decline_invitation(ctx.bob_scope, invitation.id)
      assert_receive {:invitation_removed, %Invitation{}}
      assert [] = Social.list_sent_invitations(ctx.alice_scope)
    end

    test "does not let the sender or a stranger decline", ctx do
      invitation = invitation_fixture(ctx.alice, ctx.bob)

      assert {:error, :not_found} = Social.decline_invitation(ctx.alice_scope, invitation.id)
      assert {:error, :not_found} = Social.decline_invitation(user_scope_fixture(), invitation.id)
    end
  end

  describe "accept_invitation/2" do
    test "turns the invitation into a friendship and tells both users", ctx do
      invitation = invitation_fixture(ctx.alice, ctx.bob)
      Realtime.subscribe(ctx.alice.id)

      assert {:ok, %Friendship{} = friendship} =
               Social.accept_invitation(ctx.bob_scope, invitation.id)

      assert Friendship.participant?(friendship, ctx.alice.id)
      assert Friendship.participant?(friendship, ctx.bob.id)
      assert friendship.user_a_id < friendship.user_b_id

      assert_receive {:friendship_created, %Friendship{id: id}}
      assert id == friendship.id
      assert [] = Social.list_received_invitations(ctx.bob_scope)
    end

    test "only the recipient can accept", ctx do
      invitation = invitation_fixture(ctx.alice, ctx.bob)

      assert {:error, :not_found} = Social.accept_invitation(ctx.alice_scope, invitation.id)
      assert {:error, :not_found} = Social.accept_invitation(user_scope_fixture(), invitation.id)
      assert [] = Social.list_friendships(ctx.alice_scope)
      assert [_still_pending] = Social.list_received_invitations(ctx.bob_scope)
    end

    test "cannot be accepted twice", ctx do
      invitation = invitation_fixture(ctx.alice, ctx.bob)

      assert {:ok, _friendship} = Social.accept_invitation(ctx.bob_scope, invitation.id)
      assert {:error, :not_found} = Social.accept_invitation(ctx.bob_scope, invitation.id)
    end
  end

  describe "friendships" do
    test "list_friendships/1 returns the friends of each side", ctx do
      friendship = friendship_fixture(ctx.alice, ctx.bob)

      assert [%Friendship{id: id} = for_alice] = Social.list_friendships(ctx.alice_scope)
      assert id == friendship.id
      assert Friendship.friend_of(for_alice, ctx.alice.id).id == ctx.bob.id

      assert [%Friendship{} = for_bob] = Social.list_friendships(ctx.bob_scope)
      assert Friendship.friend_of(for_bob, ctx.bob.id).id == ctx.alice.id
    end

    test "list_friendships/1 does not leak other people's friendships", ctx do
      friendship_fixture(ctx.alice, ctx.bob)

      assert [] = Social.list_friendships(user_scope_fixture())
    end

    test "get_friendship/2 only returns friendships the user is part of", ctx do
      friendship = friendship_fixture(ctx.alice, ctx.bob)

      assert {:ok, %Friendship{}} = Social.get_friendship(ctx.alice_scope, friendship.id)
      assert {:error, :not_found} = Social.get_friendship(user_scope_fixture(), friendship.id)
      assert {:error, :not_found} = Social.get_friendship(ctx.alice_scope, Ecto.UUID.generate())
      assert {:error, :not_found} = Social.get_friendship(ctx.alice_scope, "not-a-uuid")
    end

    test "the database refuses a duplicated or unordered pair", ctx do
      friendship = friendship_fixture(ctx.alice, ctx.bob)

      duplicate = Friendship.changeset(ctx.bob.id, ctx.alice.id)
      assert {:error, changeset} = Repo.insert(duplicate)
      assert errors_on(changeset).user_a_id != []

      unordered = %Friendship{user_a_id: friendship.user_b_id, user_b_id: friendship.user_a_id}
      assert_raise Ecto.ConstraintError, fn -> Repo.insert(unordered) end
    end
  end

  describe "list_suggestions/2" do
    test "excludes yourself, friends and pending invitations", ctx do
      friend = user_fixture()
      invited = user_fixture()
      inviter = user_fixture()
      stranger = user_fixture()

      friendship_fixture(ctx.alice, friend)
      invitation_fixture(ctx.alice, invited)
      invitation_fixture(inviter, ctx.alice)

      suggested_ids = ctx.alice_scope |> Social.list_suggestions() |> Enum.map(& &1.user.id)

      assert stranger.id in suggested_ids
      assert ctx.bob.id in suggested_ids
      refute ctx.alice.id in suggested_ids
      refute friend.id in suggested_ids
      refute invited.id in suggested_ids
      refute inviter.id in suggested_ids
    end

    test "counts and ranks mutual friends", ctx do
      %{alice: alice, alice_scope: scope} = ctx
      friend_one = user_fixture()
      friend_two = user_fixture()
      two_mutual = user_fixture(%{first_name: "Zed"})
      one_mutual = user_fixture(%{first_name: "Yan"})
      none_mutual = user_fixture(%{first_name: "Xia"})

      friendship_fixture(alice, friend_one)
      friendship_fixture(alice, friend_two)
      friendship_fixture(two_mutual, friend_one)
      friendship_fixture(two_mutual, friend_two)
      friendship_fixture(one_mutual, friend_one)

      by_id = scope |> Social.list_suggestions() |> Map.new(&{&1.user.id, &1.mutual_friends})

      assert by_id[two_mutual.id] == 2
      assert by_id[one_mutual.id] == 1
      assert by_id[none_mutual.id] == 0

      ranked = scope |> Social.list_suggestions() |> Enum.map(& &1.user.id)

      assert Enum.find_index(ranked, &(&1 == two_mutual.id)) <
               Enum.find_index(ranked, &(&1 == one_mutual.id))

      assert Enum.find_index(ranked, &(&1 == one_mutual.id)) <
               Enum.find_index(ranked, &(&1 == none_mutual.id))
    end

    test "respects the limit", ctx do
      for _ <- 1..3, do: user_fixture()

      assert [_, _] = Social.list_suggestions(ctx.alice_scope, 2)
    end
  end
end
