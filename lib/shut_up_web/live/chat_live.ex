defmodule ShutUpWeb.ChatLive do
  @moduledoc """
  The main screen: conversations on the left, the open conversation in the
  middle, invitations and suggestions on the right.

  This module only wires user actions to the contexts and realtime events to
  assigns. Business rules live in `ShutUp.Social` and `ShutUp.Chat`; markup
  lives in the component modules.
  """

  use ShutUpWeb, :live_view

  alias ShutUp.Chat
  alias ShutUp.Media
  alias ShutUp.Realtime
  alias ShutUp.Social
  alias ShutUp.Social.Friendship
  alias ShutUpWeb.ConversationComponents
  alias ShutUpWeb.MessageComponents
  alias ShutUpWeb.Presence
  alias ShutUpWeb.SocialComponents
  alias ShutUpWeb.UploadErrors

  @panels %{"received" => :received, "sent" => :sent, "people" => :people}

  ## Lifecycle

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    if connected?(socket) do
      Realtime.subscribe(user.id)
      Presence.subscribe()
      Presence.track_user(user.id)
    end

    {:ok,
     socket
     |> assign(
       page_title: gettext("Chat"),
       panel: nil,
       selected: nil,
       unread_ids: MapSet.new(),
       online_ids: Presence.online_user_ids()
     )
     |> assign_composer()
     |> load_social()
     |> stream(:messages, [])
     |> allow_upload(:image,
       accept: ~w(.jpg .jpeg .png),
       max_entries: 1,
       max_file_size: Media.max_bytes(),
       auto_upload: true
     )}
  end

  @impl true
  def handle_params(%{"friendship" => friendship_id}, _uri, socket) do
    {:noreply, select_conversation(socket, friendship_id)}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket |> assign(selected: nil) |> stream(:messages, [], reset: true)}
  end

  ## Events from the page

  @impl true
  def handle_event("validate", params, socket) do
    {:noreply, assign_composer(socket, Map.get(params, "message", %{}))}
  end

  def handle_event("send", params, %{assigns: %{selected: %Friendship{} = friendship}} = socket) do
    scope = socket.assigns.current_scope
    body = params |> Map.get("message", %{}) |> Map.get("body")

    with {:ok, image_path} <- consume_image(socket),
         {:ok, _message} <-
           send_or_cleanup(scope, friendship.id, %{"body" => body, "image_path" => image_path}) do
      {:noreply, socket |> assign_composer() |> push_event("composer:clear", %{})}
    else
      {:error, %Ecto.Changeset{}} -> {:noreply, socket}
      {:error, reason} -> {:noreply, put_flash(socket, :error, error_message(reason))}
    end
  end

  def handle_event("send", _params, socket), do: {:noreply, socket}

  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :image, ref)}
  end

  def handle_event("invite", %{"id" => user_id}, socket) do
    {:noreply,
     run_social_action(socket, Social.send_invitation(socket.assigns.current_scope, user_id))}
  end

  def handle_event("accept", %{"id" => invitation_id}, socket) do
    {:noreply,
     run_social_action(
       socket,
       Social.accept_invitation(socket.assigns.current_scope, invitation_id)
     )}
  end

  def handle_event("decline", %{"id" => invitation_id}, socket) do
    {:noreply,
     run_social_action(
       socket,
       Social.decline_invitation(socket.assigns.current_scope, invitation_id)
     )}
  end

  def handle_event("cancel", %{"id" => invitation_id}, socket) do
    {:noreply,
     run_social_action(
       socket,
       Social.cancel_invitation(socket.assigns.current_scope, invitation_id)
     )}
  end

  def handle_event("open-panel", %{"panel" => panel}, socket) do
    {:noreply, assign(socket, :panel, Map.get(@panels, panel))}
  end

  def handle_event("close-panel", _params, socket), do: {:noreply, assign(socket, :panel, nil)}

  ## Realtime events

  @impl true
  def handle_info({:message_created, message}, socket) do
    %{selected: selected, current_scope: scope, unread_ids: unread_ids} = socket.assigns

    cond do
      selected && selected.id == message.friendship_id ->
        {:noreply, stream_insert(socket, :messages, message)}

      message.sender_id != scope.user.id ->
        {:noreply, assign(socket, :unread_ids, MapSet.put(unread_ids, message.friendship_id))}

      true ->
        {:noreply, socket}
    end
  end

  def handle_info({event, _payload}, socket)
      when event in [:invitation_created, :invitation_removed, :friendship_created] do
    {:noreply, load_social(socket)}
  end

  def handle_info(%Phoenix.Socket.Broadcast{event: "presence_diff"}, socket) do
    {:noreply, assign(socket, :online_ids, Presence.online_user_ids())}
  end

  ## Rendering

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="grid h-full grid-cols-1 grid-rows-[minmax(0,1fr)] lg:grid-cols-[20rem_minmax(0,1fr)_20rem]">
        <aside class={[
          "min-h-0 flex-col overflow-y-auto border-r border-base-300",
          (@selected && "hidden lg:flex") || "flex"
        ]}>
          <div class="flex items-center justify-between px-4 py-3">
            <h2 class="font-semibold text-primary">{gettext("Conversations")}</h2>
            <button
              class="btn btn-ghost btn-sm lg:hidden"
              phx-click="open-panel"
              phx-value-panel="people"
            >
              <.icon name="hero-user-plus" class="size-5" /> {gettext("Add")}
            </button>
          </div>
          <ConversationComponents.conversation_list
            friendships={@friendships}
            current_user_id={@current_scope.user.id}
            selected_id={@selected && @selected.id}
            online_ids={@online_ids}
            unread_ids={@unread_ids}
          />
        </aside>

        <section class={["min-h-0 flex-col", (@selected && "flex") || "hidden lg:flex"]}>
          <MessageComponents.thread
            :if={@selected}
            friend={Friendship.friend_of(@selected, @current_scope.user.id)}
            online={
              MapSet.member?(@online_ids, Friendship.friend_of(@selected, @current_scope.user.id).id)
            }
            current_user_id={@current_scope.user.id}
            messages={@streams.messages}
            form={@composer}
            uploads={@uploads}
            back={~p"/"}
          />
          <div :if={!@selected} class="m-auto p-8 text-center text-base-content/60">
            <.icon name="hero-chat-bubble-left-right" class="mb-3 size-12" />
            <p>{gettext("Select a conversation to start...")}</p>
          </div>
        </section>

        <aside class="hidden min-h-0 flex-col overflow-y-auto border-l border-base-300 lg:flex">
          <SocialComponents.invitation_links
            id="invitation-links"
            received_count={length(@received_invitations)}
            sent_count={length(@sent_invitations)}
          />
          <h2 class="px-4 py-3 font-semibold text-primary">{gettext("Other users")}</h2>
          <SocialComponents.suggestions id="suggestions" suggestions={@suggestions} />
        </aside>
      </div>

      <SocialComponents.invitations_modal
        :if={@panel == :received}
        kind={:received}
        invitations={@received_invitations}
      />
      <SocialComponents.invitations_modal
        :if={@panel == :sent}
        kind={:sent}
        invitations={@sent_invitations}
      />

      <div :if={@panel == :people} class="modal modal-open" role="dialog" aria-modal="true">
        <div class="modal-box p-0">
          <SocialComponents.invitation_links
            id="people-invitation-links"
            received_count={length(@received_invitations)}
            sent_count={length(@sent_invitations)}
          />
          <h3 class="px-4 py-3 font-semibold text-primary">{gettext("Other users")}</h3>
          <SocialComponents.suggestions id="people-suggestions" suggestions={@suggestions} />
          <div class="modal-action p-4">
            <button class="btn btn-sm" phx-click="close-panel">{gettext("Close")}</button>
          </div>
        </div>
        <div class="modal-backdrop" phx-click="close-panel"></div>
      </div>
    </Layouts.app>
    """
  end

  ## Helpers

  defp select_conversation(socket, friendship_id) do
    scope = socket.assigns.current_scope

    with {:ok, friendship} <- Social.get_friendship(scope, friendship_id),
         {:ok, messages} <- Chat.list_messages(scope, friendship.id) do
      socket
      |> assign(
        selected: friendship,
        unread_ids: MapSet.delete(socket.assigns.unread_ids, friendship.id)
      )
      |> stream(:messages, messages, reset: true)
    else
      {:error, :not_found} ->
        socket
        |> assign(:selected, nil)
        |> stream(:messages, [], reset: true)
        |> put_flash(:error, gettext("Conversation not found."))
    end
  end

  defp load_social(socket) do
    scope = socket.assigns.current_scope

    assign(socket,
      friendships: Social.list_friendships(scope),
      received_invitations: Social.list_received_invitations(scope),
      sent_invitations: Social.list_sent_invitations(scope),
      suggestions: Social.list_suggestions(scope)
    )
  end

  defp assign_composer(socket, attrs \\ %{}) do
    assign(socket, :composer, to_form(Chat.change_message(attrs), as: :message))
  end

  # Social contexts broadcast the resulting events, so on success the page is
  # refreshed by `handle_info/2`; only failures need feedback here.
  defp run_social_action(socket, {:ok, _result}), do: socket

  defp run_social_action(socket, {:error, reason}),
    do: put_flash(socket, :error, error_message(reason))

  defp consume_image(socket) do
    results =
      consume_uploaded_entries(socket, :image, fn %{path: path}, _entry ->
        {:ok, Media.store_image(path, :message_image)}
      end)

    case results do
      [] -> {:ok, nil}
      [{:ok, image_path}] -> {:ok, image_path}
      [{:error, reason}] -> {:error, reason}
    end
  end

  # Removes the stored picture again when the message itself is rejected.
  defp send_or_cleanup(scope, friendship_id, attrs) do
    case Chat.send_message(scope, friendship_id, attrs) do
      {:ok, message} ->
        {:ok, message}

      {:error, reason} ->
        Media.delete(attrs["image_path"])
        {:error, reason}
    end
  end

  defp error_message(:already_friends), do: gettext("You are already friends.")
  defp error_message(:already_invited), do: gettext("An invitation already exists between you.")
  defp error_message(:self), do: gettext("You cannot add yourself.")
  defp error_message(:not_found), do: gettext("This item no longer exists.")

  defp error_message(reason) when reason in [:too_large, :unsupported_type, :unreadable],
    do: UploadErrors.message(reason)

  defp error_message(_other), do: gettext("Something went wrong!")
end
