defmodule ShutUpWeb.ConversationComponents do
  @moduledoc """
  The list of conversations (one per friend) shown on the left.
  """

  use ShutUpWeb, :html

  alias ShutUp.Accounts.User
  alias ShutUp.Social.Friendship
  alias ShutUpWeb.UserComponents

  attr :friendships, :list, required: true
  attr :current_user_id, :string, required: true
  attr :selected_id, :string, default: nil
  attr :online_ids, MapSet, required: true
  attr :unread_ids, MapSet, required: true

  def conversation_list(assigns) do
    ~H"""
    <nav id="conversations" class="flex flex-col divide-y divide-base-300">
      <p :if={@friendships == []} class="p-4 text-sm text-base-content/60">
        {gettext("Send requests to start a conversation...")}
      </p>

      <.conversation_row
        :for={friendship <- @friendships}
        friendship={friendship}
        current_user_id={@current_user_id}
        selected={friendship.id == @selected_id}
        unread={MapSet.member?(@unread_ids, friendship.id)}
        online_ids={@online_ids}
      />
    </nav>
    """
  end

  attr :friendship, Friendship, required: true
  attr :current_user_id, :string, required: true
  attr :selected, :boolean, required: true
  attr :unread, :boolean, required: true
  attr :online_ids, MapSet, required: true

  defp conversation_row(assigns) do
    assigns =
      assign(assigns, :friend, Friendship.friend_of(assigns.friendship, assigns.current_user_id))

    ~H"""
    <.link
      id={"conversation-#{@friendship.id}"}
      patch={~p"/?friendship=#{@friendship.id}"}
      class={["flex items-center gap-3 px-4 py-3 hover:bg-base-200", @selected && "bg-base-200"]}
    >
      <UserComponents.avatar user={@friend} online={MapSet.member?(@online_ids, @friend.id)} />
      <div class="min-w-0 flex-1">
        <p class={["truncate", @unread && "font-bold"]}>{User.full_name(@friend)}</p>
        <UserComponents.presence_label online={MapSet.member?(@online_ids, @friend.id)} />
      </div>
      <span :if={@unread} class="badge badge-primary badge-xs" aria-label={gettext("Unread messages")}></span>
    </.link>
    """
  end
end
