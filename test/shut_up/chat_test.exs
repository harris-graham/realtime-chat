defmodule ShutUp.ChatTest do
  use ShutUp.DataCase, async: true

  import ShutUp.AccountsFixtures
  import ShutUp.ChatFixtures
  import ShutUp.SocialFixtures

  alias ShutUp.Chat
  alias ShutUp.Chat.Message
  alias ShutUp.Realtime

  setup do
    alice = user_fixture()
    bob = user_fixture()
    friendship = friendship_fixture(alice, bob)

    %{
      alice: alice,
      bob: bob,
      friendship: friendship,
      alice_scope: user_scope_fixture(alice),
      bob_scope: user_scope_fixture(bob),
      stranger_scope: user_scope_fixture()
    }
  end

  describe "send_message/3" do
    test "stores the message and tells both participants", ctx do
      Realtime.subscribe(ctx.alice.id)
      Realtime.subscribe(ctx.bob.id)

      assert {:ok, %Message{} = message} =
               Chat.send_message(ctx.alice_scope, ctx.friendship.id, %{"body" => "  hi Bob  "})

      assert message.body == "hi Bob"
      assert message.sender_id == ctx.alice.id
      assert message.friendship_id == ctx.friendship.id

      # One event per participant, both in this test process.
      assert_receive {:message_created, %Message{id: id}}
      assert id == message.id
      assert_receive {:message_created, %Message{id: ^id}}
    end

    test "accepts a picture without text", ctx do
      assert {:ok, %Message{body: nil, image_path: "messages/x.png"}} =
               Chat.send_message(ctx.bob_scope, ctx.friendship.id, %{
                 "image_path" => "messages/x.png"
               })
    end

    test "rejects an empty or whitespace-only message", ctx do
      assert {:error, changeset} =
               Chat.send_message(ctx.alice_scope, ctx.friendship.id, %{"body" => "   "})

      assert "can't be blank" in errors_on(changeset).body
      assert {:error, _changeset} = Chat.send_message(ctx.alice_scope, ctx.friendship.id, %{})
    end

    test "rejects a message that is too long", ctx do
      body = String.duplicate("a", 2_001)

      assert {:error, changeset} =
               Chat.send_message(ctx.alice_scope, ctx.friendship.id, %{"body" => body})

      assert "should be at most 2000 character(s)" in errors_on(changeset).body
    end

    test "only participants can write in a conversation", ctx do
      assert {:error, :not_found} =
               Chat.send_message(ctx.stranger_scope, ctx.friendship.id, %{"body" => "hey"})

      assert {:error, :not_found} =
               Chat.send_message(ctx.alice_scope, Ecto.UUID.generate(), %{"body" => "hey"})

      assert {:error, :not_found} =
               Chat.send_message(ctx.alice_scope, "not-a-uuid", %{"body" => "hey"})
    end

    test "ignores a sender or conversation supplied in the params", ctx do
      other = friendship_fixture(user_fixture(), user_fixture())

      attrs = %{"body" => "spoof", "sender_id" => ctx.bob.id, "friendship_id" => other.id}

      assert {:ok, message} = Chat.send_message(ctx.alice_scope, ctx.friendship.id, attrs)
      assert message.sender_id == ctx.alice.id
      assert message.friendship_id == ctx.friendship.id
    end
  end

  describe "list_messages/3" do
    test "returns the conversation oldest first", ctx do
      for body <- ~w(one two three), do: message_fixture(ctx.alice, ctx.friendship, body)
      message_fixture(ctx.bob, ctx.friendship, "four")

      assert {:ok, messages} = Chat.list_messages(ctx.alice_scope, ctx.friendship.id)
      assert Enum.map(messages, & &1.body) == ~w(one two three four)
      assert {:ok, ^messages} = Chat.list_messages(ctx.bob_scope, ctx.friendship.id)
    end

    test "returns the latest messages when limited", ctx do
      for body <- ~w(one two three four), do: message_fixture(ctx.alice, ctx.friendship, body)

      assert {:ok, messages} = Chat.list_messages(ctx.alice_scope, ctx.friendship.id, limit: 2)
      assert Enum.map(messages, & &1.body) == ~w(three four)
    end

    test "does not mix conversations", ctx do
      other = friendship_fixture(ctx.alice, user_fixture())
      message_fixture(ctx.alice, other, "elsewhere")
      message_fixture(ctx.alice, ctx.friendship, "here")

      assert {:ok, [%Message{body: "here"}]} =
               Chat.list_messages(ctx.alice_scope, ctx.friendship.id)
    end

    test "only participants can read a conversation", ctx do
      message_fixture(ctx.alice, ctx.friendship, "private")

      assert {:error, :not_found} = Chat.list_messages(ctx.stranger_scope, ctx.friendship.id)
      assert {:error, :not_found} = Chat.list_messages(ctx.alice_scope, "not-a-uuid")
    end
  end

  describe "change_message/1" do
    test "returns a changeset for the composer form" do
      assert %Ecto.Changeset{} = Chat.change_message(%{"body" => "draft"})
    end
  end
end
