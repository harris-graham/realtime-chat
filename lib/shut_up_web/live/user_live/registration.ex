defmodule ShutUpWeb.UserLive.Registration do
  @moduledoc """
  Account creation. Once the user is created the form is submitted a second
  time, natively, to the login endpoint so that the new user is signed in.
  """

  use ShutUpWeb, :live_view

  alias ShutUp.Accounts
  alias ShutUp.Accounts.User
  alias ShutUp.Media
  alias ShutUpWeb.UploadErrors
  alias ShutUpWeb.UserAuth
  alias ShutUpWeb.UserComponents
  alias ShutUpWeb.UserLive.AvatarUpload

  @impl true
  def mount(_params, _session, %{assigns: %{current_scope: %{user: _user}}} = socket) do
    {:ok, redirect(socket, to: UserAuth.signed_in_path(socket))}
  end

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(page_title: gettext("Sign up"), trigger_submit: false)
     |> assign_form(Accounts.change_registration(%User{}))
     |> AvatarUpload.allow()}
  end

  @impl true
  def handle_event("validate", %{"user" => user_params}, socket) do
    changeset = Accounts.change_registration(%User{}, user_params)
    {:noreply, assign_form(socket, changeset, validate: true)}
  end

  def handle_event("save", %{"user" => user_params}, socket) do
    case AvatarUpload.consume(socket) do
      {:ok, avatar_path} -> register(socket, user_params, avatar_path)
      {:error, reason} -> {:noreply, put_flash(socket, :error, UploadErrors.message(reason))}
    end
  end

  defp register(socket, user_params, avatar_path) do
    case Accounts.register_user(AvatarUpload.put_avatar(user_params, avatar_path)) do
      {:ok, _user} ->
        # Keep the submitted values in the form: they are posted to the login
        # endpoint as soon as `trigger_submit` is set.
        changeset = Accounts.change_registration(%User{}, user_params)
        {:noreply, socket |> assign(trigger_submit: true) |> assign_form(changeset)}

      {:error, %Ecto.Changeset{} = changeset} ->
        Media.delete(avatar_path)
        {:noreply, assign_form(socket, changeset, validate: true)}
    end
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset, opts \\ []) do
    changeset = if opts[:validate], do: Map.put(changeset, :action, :validate), else: changeset
    assign(socket, :form, to_form(changeset, as: "user"))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-sm p-6">
        <div class="text-center">
          <.header>
            {gettext("Sign up")}
            <:subtitle>
              {gettext("Already have an account?")}
              <.link navigate={~p"/users/log-in"} class="font-semibold text-brand hover:underline">
                {gettext("Log in")}
              </.link>
            </:subtitle>
          </.header>
        </div>

        <.form
          for={@form}
          id="registration_form"
          action={~p"/users/log-in"}
          method="post"
          phx-submit="save"
          phx-change="validate"
          phx-trigger-action={@trigger_submit}
          class="mt-6"
        >
          <.input
            field={@form[:first_name]}
            type="text"
            label={gettext("First name")}
            autocomplete="given-name"
            required
          />
          <.input
            field={@form[:last_name]}
            type="text"
            label={gettext("Last name")}
            autocomplete="family-name"
            required
          />
          <UserComponents.avatar_field upload={@uploads.avatar} />
          <.input
            field={@form[:username]}
            type="text"
            label={gettext("Username")}
            autocomplete="username"
            spellcheck="false"
            required
          />
          <.input
            field={@form[:password]}
            type="password"
            label={gettext("Password")}
            autocomplete="new-password"
            required
          />
          <.input
            field={@form[:password_confirmation]}
            type="password"
            label={gettext("Confirm password")}
            autocomplete="new-password"
            required
          />
          <.button class="btn btn-primary w-full" phx-disable-with={gettext("Creating account...")}>
            {gettext("Create an account")}
          </.button>
        </.form>
      </div>
    </Layouts.app>
    """
  end
end
