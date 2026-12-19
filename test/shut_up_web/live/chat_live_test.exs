defmodule ShutUpWeb.ChatLiveTest do
  use ShutUpWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import ShutUp.AccountsFixtures
  import ShutUp.ChatFixtures
  import ShutUp.SocialFixtures

  alias ShutUp.Accounts.Scope
  alias ShutUp.Chat
  alias ShutUp.Social

  @png <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A, "pixels">>

  # Realtime updates (presence) arrive asynchronously: retry for a short while.
  defp eventually(fun, attempts \\ 50) do
    if fun.() do
      true
    else
      if attempts > 0 do
        Process.sleep(20)
        eventually(fun, attempts - 1)
      else
        flunk("condition was not met in time")
      end
    end
  end

  defp open_chat(conn, user, path \\ ~p"/") do
    {:ok, lv, html} = conn |> log_in_user(user) |> live(path)
    {lv, html}
  end

  test "requires a logged-in user", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/users/log-in"}}} = live(conn, ~p"/")
  end

  describe "without any friend" do
    setup :register_and_log_in_user

    test "explains how to start", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/")

      assert html =~ "Send requests to start a conversation..."
      assert html =~ "Select a conversation to start..."
    end

    test "suggests other users and sends an invitation", %{conn: conn} do
      other = user_fixture(%{first_name: "Linus"})
      {:ok, lv, html} = live(conn, ~p"/")

      assert html =~ "Linus"
      assert has_element?(lv, "#suggestions-#{other.id}")

      lv |> element("#suggestions-#{other.id} button", "Add") |> render_click()

      refute has_element?(lv, "#suggestions-#{other.id}")
      assert render(lv) =~ "1 request"
    end

    test "lists sent requests and cancels one", %{conn: conn, user: user} do
      other = user_fixture()
      invitation = invitation_fixture(user, other)
      {:ok, lv, _html} = live(conn, ~p"/")

      lv |> element("#invitation-links-sent") |> render_click()
      assert has_element?(lv, "#invitation-#{invitation.id}")

      lv |> element("#invitation-#{invitation.id} button[phx-click=cancel]") |> render_click()

      refute has_element?(lv, "#invitation-#{invitation.id}")
      assert [] = Social.list_sent_invitations(Scope.for_user(user))
    end

    test "ignores tampered ids and unknown panels", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/")

      assert render_click(lv, "invite", %{"id" => "nope"}) =~ "This item no longer exists."

      assert render_click(lv, "accept", %{"id" => Ecto.UUID.generate()}) =~
               "This item no longer exists."

      assert render_click(lv, "open-panel", %{"panel" => "bogus"})
      refute has_element?(lv, ".modal")
    end

    test "does nothing when sending without a conversation", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/")

      assert render_hook(lv, "send", %{"message" => %{"body" => "lost"}})
    end

    test "opens the people panel used on small screens", %{conn: conn} do
      other = user_fixture(%{first_name: "Margaret"})
      {:ok, lv, _html} = live(conn, ~p"/")

      html = render_click(lv, "open-panel", %{"panel" => "people"})
      assert html =~ "Margaret"
      assert has_element?(lv, ".modal")

      render_click(lv, "close-panel", %{})
      refute has_element?(lv, ".modal")
      assert other.id
    end
  end

  describe "invitations in realtime" do
    test "the recipient is told, accepts, and both get the conversation", %{conn: conn} do
      alice = user_fixture(%{first_name: "Alice"})
      bob = user_fixture(%{first_name: "Bob"})
      {alice_lv, _} = open_chat(conn, alice)
      {bob_lv, _} = open_chat(build_conn(), bob)

      {:ok, invitation} = Social.send_invitation(user_scope_fixture(alice), bob.id)

      assert render(bob_lv) =~ "1 invitation"
      refute has_element?(bob_lv, "#suggestions-#{alice.id}")

      bob_lv |> element("#invitation-links-received") |> render_click()
      assert has_element?(bob_lv, "#invitation-#{invitation.id}")
      bob_lv |> element("#invitation-#{invitation.id} button", "Accept") |> render_click()

      assert [friendship] = Social.list_friendships(user_scope_fixture(bob))
      assert has_element?(bob_lv, "#conversation-#{friendship.id}")
      assert has_element?(alice_lv, "#conversation-#{friendship.id}")
      assert render(bob_lv) =~ "0 invitations"
    end

    test "declining removes the request on the sender's side", %{conn: conn} do
      alice = user_fixture()
      bob = user_fixture()
      {alice_lv, _} = open_chat(conn, alice)
      {bob_lv, _} = open_chat(build_conn(), bob)
      {:ok, invitation} = Social.send_invitation(user_scope_fixture(alice), bob.id)
      assert render(alice_lv) =~ "1 request"

      bob_lv |> element("#invitation-links-received") |> render_click()

      bob_lv
      |> element("#invitation-#{invitation.id} button[phx-click=decline]")
      |> render_click()

      assert render(alice_lv) =~ "0 requests"
      # Alice can invite Bob again.
      assert has_element?(alice_lv, "#suggestions-#{bob.id}")
    end
  end

  describe "conversations" do
    setup %{conn: conn} do
      alice = user_fixture(%{first_name: "Alice", last_name: "Anderson"})
      bob = user_fixture(%{first_name: "Bob", last_name: "Brown"})
      friendship = friendship_fixture(alice, bob)
      %{conn: conn, alice: alice, bob: bob, friendship: friendship}
    end

    test "lists friends and opens a conversation with its history", ctx do
      message_fixture(ctx.bob, ctx.friendship, "earlier message")
      {lv, html} = open_chat(ctx.conn, ctx.alice)

      assert html =~ "Bob Brown"
      refute html =~ "earlier message"

      lv |> element("#conversation-#{ctx.friendship.id}") |> render_click()

      assert_patch(lv, ~p"/?friendship=#{ctx.friendship.id}")
      assert render(lv) =~ "earlier message"
    end

    test "loads the conversation from the URL", ctx do
      message_fixture(ctx.alice, ctx.friendship, "hello from the url")
      {_lv, html} = open_chat(ctx.conn, ctx.bob, ~p"/?friendship=#{ctx.friendship.id}")

      assert html =~ "hello from the url"
      assert html =~ "Alice Anderson"
    end

    test "refuses a conversation the user is not part of", ctx do
      stranger = user_fixture()
      {lv, html} = open_chat(ctx.conn, stranger, ~p"/?friendship=#{ctx.friendship.id}")

      assert html =~ "Conversation not found."
      refute has_element?(lv, "#messages")
      refute has_element?(lv, "#composer")
    end

    test "survives a malformed conversation id", ctx do
      {_lv, html} = open_chat(ctx.conn, ctx.alice, "/?friendship=not-a-uuid")

      assert html =~ "Conversation not found."
    end

    test "sends a message that both sides see at once", ctx do
      path = ~p"/?friendship=#{ctx.friendship.id}"
      {alice_lv, _} = open_chat(ctx.conn, ctx.alice, path)
      {bob_lv, _} = open_chat(build_conn(), ctx.bob, path)

      alice_lv |> form("#composer", message: %{body: "Hello Bob!"}) |> render_submit()

      assert render(alice_lv) =~ "Hello Bob!"
      assert render(bob_lv) =~ "Hello Bob!"

      assert {:ok, [%{body: "Hello Bob!"}]} =
               Chat.list_messages(user_scope_fixture(ctx.bob), ctx.friendship.id)
    end

    test "ignores an empty message", ctx do
      {lv, _} = open_chat(ctx.conn, ctx.alice, ~p"/?friendship=#{ctx.friendship.id}")

      lv |> form("#composer", message: %{body: "   "}) |> render_submit()

      assert {:ok, []} = Chat.list_messages(user_scope_fixture(ctx.alice), ctx.friendship.id)
    end

    test "sends a picture", ctx do
      {lv, _} = open_chat(ctx.conn, ctx.alice, ~p"/?friendship=#{ctx.friendship.id}")

      image =
        file_input(lv, "#composer", :image, [%{name: "pic.png", content: @png, type: "image/png"}])

      render_upload(image, "pic.png")
      lv |> form("#composer", message: %{body: ""}) |> render_submit()

      assert has_element?(lv, "#messages img[src^='/uploads/messages/']")

      assert {:ok, [%{image_path: "messages/" <> _ = path}]} =
               Chat.list_messages(user_scope_fixture(ctx.alice), ctx.friendship.id)

      ShutUp.Media.delete(path)
    end

    test "refuses a file that is not a picture", ctx do
      {lv, _} = open_chat(ctx.conn, ctx.alice, ~p"/?friendship=#{ctx.friendship.id}")

      image =
        file_input(lv, "#composer", :image, [
          %{name: "x.exe", content: "MZ", type: "application/octet-stream"}
        ])

      assert {:error, [[_ref, :not_accepted]]} = render_upload(image, "x.exe")
    end

    test "marks a conversation as unread until it is opened", ctx do
      {lv, _} = open_chat(ctx.conn, ctx.alice)
      refute has_element?(lv, "#conversation-#{ctx.friendship.id} [aria-label='Unread messages']")

      message_fixture(ctx.bob, ctx.friendship, "are you there?")
      assert render(lv) =~ "Unread messages"

      lv |> element("#conversation-#{ctx.friendship.id}") |> render_click()
      refute has_element?(lv, "#conversation-#{ctx.friendship.id} [aria-label='Unread messages']")
    end

    test "shows when a friend is online", ctx do
      {alice_lv, _} = open_chat(ctx.conn, ctx.alice)
      row = "#conversation-#{ctx.friendship.id}"

      assert eventually(fn -> render(alice_lv) =~ "Offline" end)
      refute has_element?(alice_lv, "#{row} .avatar-online")

      {bob_lv, _} = open_chat(build_conn(), ctx.bob)
      assert eventually(fn -> has_element?(alice_lv, "#{row} .avatar-online") end)

      GenServer.stop(bob_lv.pid)
      assert eventually(fn -> has_element?(alice_lv, "#{row} .avatar-offline") end)
    end
  end
end
