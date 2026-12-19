defmodule ShutUpWeb.Layouts do
  @moduledoc """
  Page layouts: the HTML skeleton (`root.html.heex`) and the app shell.
  """
  use ShutUpWeb, :html

  alias ShutUp.Accounts.User
  alias ShutUpWeb.UserComponents

  embed_templates "layouts/*"

  @doc """
  The app shell: a top bar with the signed-in user's menu and the page content
  filling the remaining height.

  ## Examples

      <Layouts.app flash={@flash} current_scope={@current_scope}>
        <h1>Content</h1>
      </Layouts.app>
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :current_scope, :map, default: nil, doc: "the current scope"
  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <div class="flex h-dvh flex-col">
      <header class="navbar border-b border-base-300 bg-base-100 px-4">
        <div class="flex-1">
          <.link navigate={~p"/"} class="text-xl font-extrabold tracking-tight text-primary">
            {gettext("SHUT UP")}
          </.link>
        </div>
        <div class="flex flex-none items-center gap-3">
          <.theme_toggle />
          <.user_menu :if={@current_scope && @current_scope.user} user={@current_scope.user} />
        </div>
      </header>

      <main class="min-h-0 flex-1 overflow-y-auto">
        {render_slot(@inner_block)}
      </main>

      <.flash_group flash={@flash} />
    </div>
    """
  end

  attr :user, User, required: true

  defp user_menu(assigns) do
    ~H"""
    <div class="dropdown dropdown-end">
      <div tabindex="0" role="button" class="btn btn-ghost btn-circle avatar-button">
        <UserComponents.avatar user={@user} size="w-9" />
      </div>
      <ul
        tabindex="0"
        class="menu dropdown-content z-10 mt-3 w-56 rounded-box bg-base-100 p-2 shadow"
      >
        <li class="menu-title">{User.full_name(@user)}</li>
        <li>
          <.link navigate={~p"/users/settings"}>
            <.icon name="hero-cog-6-tooth" class="size-4" /> {gettext("Account")}
          </.link>
        </li>
        <li>
          <.link href={~p"/users/log-out"} method="delete">
            <.icon name="hero-arrow-right-start-on-rectangle" class="size-4" /> {gettext("Log out")}
          </.link>
        </li>
      </ul>
    </div>
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 [[data-theme-source=system]_&]:!left-0 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
