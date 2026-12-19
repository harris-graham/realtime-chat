defmodule ShutUp.ChatFixtures do
  @moduledoc """
  Test helpers for creating entities via the `ShutUp.Chat` context.
  """

  use Boundary, top_level?: true, check: [in: false, out: false]

  alias ShutUp.Accounts.Scope
  alias ShutUp.Chat

  @doc "`sender` posts a text message in `friendship`."
  def message_fixture(sender, friendship, body \\ "hello") do
    {:ok, message} = Chat.send_message(Scope.for_user(sender), friendship.id, %{"body" => body})
    message
  end
end
