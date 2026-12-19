# Demo data for development:
#
#     mix run priv/repo/seeds.exs      (also part of `mix setup`)
#
# Creates three accounts (password: "password123"). Alice and Bob are already
# friends, Carol is not, so both the conversation and the invitation flows can
# be tried straight away. Running it again does nothing.

if Mix.env() == :dev do
  alias ShutUp.Accounts
  alias ShutUp.Accounts.Scope
  alias ShutUp.Chat
  alias ShutUp.Social

  password = "password123"

  ensure_user = fn username, first_name, last_name ->
    case Accounts.get_user_by_username_and_password(username, password) do
      nil ->
        {:ok, user} =
          Accounts.register_user(%{
            username: username,
            first_name: first_name,
            last_name: last_name,
            password: password
          })

        user

      user ->
        user
    end
  end

  alice = ensure_user.("alice", "Alice", "Martin")
  bob = ensure_user.("bob", "Bob", "Durand")
  _carol = ensure_user.("carol", "Carol", "Petit")

  alice_scope = Scope.for_user(alice)
  bob_scope = Scope.for_user(bob)

  if Social.list_friendships(alice_scope) == [] do
    {:ok, invitation} = Social.send_invitation(alice_scope, bob.id)
    {:ok, friendship} = Social.accept_invitation(bob_scope, invitation.id)

    {:ok, _} = Chat.send_message(alice_scope, friendship.id, %{"body" => "Salut Bob !"})
    {:ok, _} = Chat.send_message(bob_scope, friendship.id, %{"body" => "Salut Alice, ça va ?"})
  end

  IO.puts("Demo accounts ready: alice, bob, carol (password: #{password})")
end
