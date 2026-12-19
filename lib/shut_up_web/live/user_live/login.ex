defmodule ShutUpWeb.UserLive.Login do
  @moduledoc """
  Username and password sign-in. The form posts to
  `ShutUpWeb.UserSessionController` because the session cookie can only be
  written during a regular HTTP request.
  """

  use ShutUpWeb, :live_view

  alias ShutUpWeb.UserAuth

  @impl true
  def mount(_params, _session, %{assigns: %{current_scope: %{user: _user}}} = socket) do
    {:ok, redirect(socket, to: UserAuth.signed_in_path(socket))}
  end

  def mount(_params, _session, socket) do
    username = Phoenix.Flash.get(socket.assigns.flash, :username)

    {:ok,
     assign(socket,
       page_title: gettext("Log in"),
       form: to_form(%{"username" => username}, as: "user")
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-sm p-6">
        <div class="text-center">
          <.header>
            {gettext("Log in")}
            <:subtitle>
              {gettext("Don't have an account?")}
              <.link navigate={~p"/users/register"} class="font-semibold text-brand hover:underline">
                {gettext("Sign up")}
              </.link>
            </:subtitle>
          </.header>
        </div>

        <.form :let={f} for={@form} id="login_form" action={~p"/users/log-in"} class="mt-6">
          <.input
            field={f[:username]}
            type="text"
            label={gettext("Username")}
            autocomplete="username"
            spellcheck="false"
            required
            phx-mounted={JS.focus()}
          />
          <.input
            field={f[:password]}
            type="password"
            label={gettext("Password")}
            autocomplete="current-password"
            required
          />
          <.input field={f[:remember_me]} type="checkbox" label={gettext("Keep me logged in")} />
          <.button class="btn btn-primary w-full">
            {gettext("Log in")} <span aria-hidden="true">→</span>
          </.button>
        </.form>
      </div>
    </Layouts.app>
    """
  end
end
