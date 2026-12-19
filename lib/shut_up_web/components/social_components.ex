defmodule ShutUpWeb.SocialComponents do
  @moduledoc """
  Friend requests and people suggestions.
  """

  use ShutUpWeb, :html

  alias ShutUp.Accounts.User
  alias ShutUp.Social.Invitation
  alias ShutUpWeb.RelativeTime
  alias ShutUpWeb.UserComponents

  @doc """
  People the current user could add, with the number of mutual friends.

  The list can appear twice on a page (sidebar and small-screen modal), so
  every DOM id is derived from the required `id`.
  """
  attr :id, :string, required: true
  attr :suggestions, :list, required: true

  def suggestions(assigns) do
    ~H"""
    <ul id={@id} class="divide-y divide-base-300">
      <li :if={@suggestions == []} class="p-4 text-sm text-base-content/60">
        {gettext("Nobody to suggest for now...")}
      </li>
      <li
        :for={%{user: user, mutual_friends: mutual} <- @suggestions}
        id={"#{@id}-#{user.id}"}
        class="flex items-center gap-3 px-4 py-3"
      >
        <UserComponents.avatar user={user} />
        <div class="min-w-0 flex-1">
          <p class="truncate">{User.full_name(user)}</p>
          <p class="text-xs text-base-content/60">
            {ngettext("%{count} mutual friend", "%{count} mutual friends", mutual)}
          </p>
        </div>
        <button class="btn btn-primary btn-sm" phx-click="invite" phx-value-id={user.id}>
          {gettext("Add")}
        </button>
      </li>
    </ul>
    """
  end

  @doc """
  Entry points to the received and sent invitations, with their counts.

  Like `suggestions/1`, it can appear twice on a page, so ids derive from `id`.
  """
  attr :id, :string, required: true
  attr :received_count, :integer, required: true
  attr :sent_count, :integer, required: true

  def invitation_links(assigns) do
    ~H"""
    <div id={@id} class="flex flex-col divide-y divide-base-300 border-b border-base-300">
      <button
        id={"#{@id}-received"}
        class="btn btn-ghost justify-start rounded-none"
        phx-click="open-panel"
        phx-value-panel="received"
      >
        <.icon name="hero-envelope" class="size-5" />
        {ngettext("%{count} invitation", "%{count} invitations", @received_count)}
      </button>
      <button
        id={"#{@id}-sent"}
        class="btn btn-ghost justify-start rounded-none"
        phx-click="open-panel"
        phx-value-panel="sent"
      >
        <.icon name="hero-paper-airplane" class="size-5" />
        {ngettext("%{count} request", "%{count} requests", @sent_count)}
      </button>
    </div>
    """
  end

  @doc """
  Modal listing invitations. `kind` is `:received` (accept / decline) or
  `:sent` (cancel).
  """
  attr :kind, :atom, values: [:received, :sent], required: true
  attr :invitations, :list, required: true

  def invitations_modal(assigns) do
    ~H"""
    <div
      id={"#{@kind}-invitations-modal"}
      class="modal modal-open"
      role="dialog"
      aria-modal="true"
      phx-window-keydown="close-panel"
      phx-key="escape"
    >
      <div class="modal-box">
        <h3 class="mb-4 text-lg font-bold">
          {if @kind == :received, do: gettext("Invitations"), else: gettext("Requests")}
        </h3>

        <ul class="divide-y divide-base-300">
          <li :if={@invitations == []} class="py-4 text-center text-sm text-base-content/60">
            {if @kind == :received,
              do: gettext("No invitation for now..."),
              else: gettext("No request for now...")}
          </li>
          <li
            :for={invitation <- @invitations}
            id={"invitation-#{invitation.id}"}
            class="flex items-center gap-3 py-3"
          >
            <UserComponents.avatar user={other_user(invitation, @kind)} />
            <div class="min-w-0 flex-1">
              <p class="truncate">{User.full_name(other_user(invitation, @kind))}</p>
              <p class="text-xs text-base-content/60">
                {RelativeTime.format(invitation.inserted_at)}
              </p>
            </div>
            <button
              :if={@kind == :received}
              class="btn btn-primary btn-sm"
              phx-click="accept"
              phx-value-id={invitation.id}
            >
              {gettext("Accept")}
            </button>
            <button
              class="btn btn-ghost btn-sm btn-circle"
              phx-click={if @kind == :received, do: "decline", else: "cancel"}
              phx-value-id={invitation.id}
              aria-label={
                if @kind == :received, do: gettext("Decline"), else: gettext("Cancel the request")
              }
            >
              <.icon name="hero-x-mark" class="size-4" />
            </button>
          </li>
        </ul>

        <div class="modal-action">
          <button class="btn btn-sm" phx-click="close-panel">{gettext("Close")}</button>
        </div>
      </div>
      <div class="modal-backdrop" phx-click="close-panel"></div>
    </div>
    """
  end

  @spec other_user(Invitation.t(), :received | :sent) :: User.t()
  defp other_user(%Invitation{sender: sender}, :received), do: sender
  defp other_user(%Invitation{recipient: recipient}, :sent), do: recipient
end
