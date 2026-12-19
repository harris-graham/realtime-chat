defmodule ShutUp.SocialFixtures do
  @moduledoc """
  Test helpers for creating entities via the `ShutUp.Social` context.
  """

  use Boundary, top_level?: true, check: [in: false, out: false]

  alias ShutUp.Accounts.Scope
  alias ShutUp.Social

  @doc "`sender` invites `recipient`; returns the invitation."
  def invitation_fixture(sender, recipient) do
    {:ok, invitation} = Social.send_invitation(Scope.for_user(sender), recipient.id)
    invitation
  end

  @doc "Makes `user_a` and `user_b` friends; returns the friendship."
  def friendship_fixture(user_a, user_b) do
    invitation = invitation_fixture(user_a, user_b)
    {:ok, friendship} = Social.accept_invitation(Scope.for_user(user_b), invitation.id)
    friendship
  end
end
