defmodule ShutUpWeb.UserComponents do
  @moduledoc """
  Components that display a user.
  """

  use ShutUpWeb, :html

  alias ShutUp.Accounts.User
  alias ShutUp.Media
  alias ShutUpWeb.UploadErrors

  @doc """
  A round avatar: the uploaded picture, or the user's initials when there is
  none. When `online` is a boolean, a status dot is shown.
  """
  attr :user, User, required: true
  attr :size, :string, default: "w-10", doc: "a Tailwind width class"
  attr :online, :boolean, default: nil, doc: "`nil` hides the status dot"

  def avatar(assigns) do
    ~H"""
    <div class={[
      "avatar",
      is_nil(@user.avatar_path) && "avatar-placeholder",
      @online == true && "avatar-online",
      @online == false && "avatar-offline"
    ]}>
      <div class={[
        @size,
        "rounded-full",
        is_nil(@user.avatar_path) && "bg-neutral text-neutral-content"
      ]}>
        <img :if={@user.avatar_path} src={Media.url(@user.avatar_path)} alt={User.full_name(@user)} />
        <span :if={is_nil(@user.avatar_path)} class="text-sm">{initials(@user)}</span>
      </div>
    </div>
    """
  end

  @doc "File input with live preview and errors for the `:avatar` upload."
  attr :upload, :any, required: true, doc: "the `Phoenix.LiveView.UploadConfig`"

  def avatar_field(assigns) do
    ~H"""
    <fieldset class="fieldset mb-2">
      <legend class="fieldset-legend">{gettext("Picture")}</legend>
      <.live_file_input upload={@upload} class="file-input w-full" />
      <div :for={entry <- @upload.entries} class="mt-2 flex items-center gap-3">
        <.live_img_preview entry={entry} class="size-12 rounded-full object-cover" />
        <span :for={error <- upload_errors(@upload, entry)} class="text-sm text-error">
          {UploadErrors.message(error)}
        </span>
      </div>
      <span :for={error <- upload_errors(@upload)} class="text-sm text-error">
        {UploadErrors.message(error)}
      </span>
    </fieldset>
    """
  end

  @doc "Name followed by the online state, used under a name in lists."
  attr :online, :boolean, required: true

  def presence_label(assigns) do
    ~H"""
    <span class={["text-xs", (@online && "text-success") || "text-base-content/60"]}>
      {if @online, do: gettext("Online"), else: gettext("Offline")}
    </span>
    """
  end

  defp initials(%User{first_name: first, last_name: last}) do
    [first, last]
    |> Enum.map(&String.first/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.join()
    |> String.upcase()
  end
end
