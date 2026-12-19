defmodule ShutUpWeb.MessageComponents do
  @moduledoc """
  The open conversation: header, message list and composer.
  """

  use ShutUpWeb, :html

  alias ShutUp.Accounts.User
  alias ShutUp.Chat.Message
  alias ShutUp.Media
  alias ShutUpWeb.RelativeTime
  alias ShutUpWeb.UploadErrors
  alias ShutUpWeb.UserComponents

  attr :friend, User, required: true
  attr :online, :boolean, required: true
  attr :current_user_id, :string, required: true
  attr :messages, :any, required: true, doc: "the `:messages` LiveView stream"
  attr :form, Phoenix.HTML.Form, required: true
  attr :uploads, :map, required: true
  attr :back, :string, required: true, doc: "path of the conversation list (small screens)"

  def thread(assigns) do
    ~H"""
    <section class="flex h-full min-h-0 flex-col">
      <header class="flex items-center gap-3 border-b border-base-300 px-4 py-3">
        <.link
          patch={@back}
          class="btn btn-ghost btn-sm btn-circle lg:hidden"
          aria-label={gettext("Back")}
        >
          <.icon name="hero-arrow-left" class="size-5" />
        </.link>
        <UserComponents.avatar user={@friend} online={@online} />
        <div>
          <h2 class="font-semibold">{User.full_name(@friend)}</h2>
          <UserComponents.presence_label online={@online} />
        </div>
      </header>

      <div
        id="messages"
        phx-update="stream"
        phx-hook="ScrollBottom"
        class="min-h-0 flex-1 overflow-y-auto p-4"
      >
        <p id="messages-empty" class="hidden only:block text-center text-sm text-base-content/60">
          {gettext("Start a conversation with %{name}", name: User.full_name(@friend))}
        </p>
        <.message_bubble
          :for={{dom_id, message} <- @messages}
          id={dom_id}
          message={message}
          own={message.sender_id == @current_user_id}
          friend={@friend}
        />
      </div>

      <.composer form={@form} uploads={@uploads} />
    </section>
    """
  end

  attr :id, :string, required: true
  attr :message, Message, required: true
  attr :own, :boolean, required: true
  attr :friend, User, required: true

  def message_bubble(assigns) do
    ~H"""
    <div id={@id} class={["chat", (@own && "chat-end") || "chat-start"]}>
      <div :if={!@own} class="chat-image">
        <UserComponents.avatar user={@friend} size="w-8" />
      </div>
      <div class={["chat-bubble max-w-[75%] break-words", @own && "chat-bubble-primary"]}>
        <img
          :if={@message.image_path}
          src={Media.url(@message.image_path)}
          alt={gettext("Picture")}
          class="mb-1 max-h-72 rounded"
          loading="lazy"
        />
        <p :if={@message.body} class="whitespace-pre-wrap">{@message.body}</p>
      </div>
      <time
        class="chat-footer text-xs opacity-60"
        datetime={DateTime.to_iso8601(@message.inserted_at)}
      >
        {RelativeTime.format(@message.inserted_at)}
      </time>
    </div>
    """
  end

  attr :form, Phoenix.HTML.Form, required: true
  attr :uploads, :map, required: true

  def composer(assigns) do
    ~H"""
    <.form
      for={@form}
      id="composer"
      phx-change="validate"
      phx-submit="send"
      class="border-t border-base-300 p-3"
    >
      <div :for={entry <- @uploads.image.entries} class="mb-2 flex items-center gap-2 text-sm">
        <.live_img_preview entry={entry} class="size-16 rounded object-cover" />
        <button
          type="button"
          phx-click="cancel-upload"
          phx-value-ref={entry.ref}
          class="btn btn-ghost btn-xs"
          aria-label={gettext("Remove picture")}
        >
          <.icon name="hero-x-mark" class="size-4" />
        </button>
        <span :for={error <- upload_errors(@uploads.image, entry)} class="text-error">
          {UploadErrors.message(error)}
        </span>
      </div>

      <div class="flex items-end gap-2">
        <label class="btn btn-ghost btn-circle" title={gettext("Send a picture")}>
          <.icon name="hero-photo" class="size-5" />
          <.live_file_input upload={@uploads.image} class="hidden" />
        </label>
        <textarea
          id="composer-body"
          name={@form[:body].name}
          phx-hook="ComposerKeys"
          rows="1"
          class="textarea textarea-bordered flex-1 resize-none"
          placeholder={gettext("Write a message")}
        >{Phoenix.HTML.Form.normalize_value("textarea", @form[:body].value)}</textarea>
        <button type="submit" class="btn btn-primary btn-circle" aria-label={gettext("Send")}>
          <.icon name="hero-paper-airplane" class="size-5" />
        </button>
      </div>
    </.form>
    """
  end
end
