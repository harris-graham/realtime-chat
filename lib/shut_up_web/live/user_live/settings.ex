defmodule ShutUpWeb.UserLive.Settings do
  @moduledoc """
  Account settings: profile (names, username, picture) and password.
  """

  use ShutUpWeb, :live_view

  alias ShutUp.Accounts
  alias ShutUp.Accounts.Scope
  alias ShutUp.Media
  alias ShutUpWeb.UploadErrors
  alias ShutUpWeb.UserAuth
  alias ShutUpWeb.UserComponents
  alias ShutUpWeb.UserLive.AvatarUpload

  @impl true
  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope

    {:ok,
     socket
     |> assign(page_title: gettext("Account"))
     |> assign_profile_form(Accounts.change_profile(scope))
     |> assign_password_form(Accounts.change_password(scope))
     |> AvatarUpload.allow()}
  end

  @impl true
  def handle_event("validate_profile", %{"profile" => params}, socket) do
    changeset = Accounts.change_profile(socket.assigns.current_scope, params)
    {:noreply, assign_profile_form(socket, changeset, validate: true)}
  end

  def handle_event("save_profile", %{"profile" => params}, socket) do
    scope = socket.assigns.current_scope

    with {:ok, avatar_path} <- AvatarUpload.consume(socket),
         {:ok, user} <- update_profile(scope, params, avatar_path) do
      {:noreply,
       socket
       |> assign(:current_scope, Scope.for_user(user))
       |> assign_profile_form(Accounts.change_profile(Scope.for_user(user)))
       |> put_flash(:info, gettext("Profile updated."))}
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_profile_form(socket, changeset, validate: true)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, UploadErrors.message(reason))}
    end
  end

  def handle_event("validate_password", %{"password" => params}, socket) do
    changeset = Accounts.change_password(socket.assigns.current_scope, params)
    {:noreply, assign_password_form(socket, changeset, validate: true)}
  end

  def handle_event("save_password", %{"password" => params}, socket) do
    case Accounts.update_password(socket.assigns.current_scope, params) do
      {:ok, {_user, expired_tokens}} ->
        UserAuth.disconnect_sessions(expired_tokens)

        {:noreply,
         socket
         |> put_flash(:info, gettext("Password updated. Please log in again."))
         |> redirect(to: ~p"/users/log-in")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_password_form(socket, changeset, validate: true)}
    end
  end

  # A new picture that could not be saved with the profile must not stay on disk.
  defp update_profile(scope, params, avatar_path) do
    case Accounts.update_profile(scope, AvatarUpload.put_avatar(params, avatar_path)) do
      {:ok, user} ->
        {:ok, user}

      {:error, changeset} ->
        Media.delete(avatar_path)
        {:error, changeset}
    end
  end

  defp assign_profile_form(socket, changeset, opts \\ []) do
    assign(socket, :profile_form, to_form(maybe_validate(changeset, opts), as: "profile"))
  end

  defp assign_password_form(socket, changeset, opts \\ []) do
    assign(socket, :password_form, to_form(maybe_validate(changeset, opts), as: "password"))
  end

  defp maybe_validate(changeset, opts) do
    if opts[:validate], do: Map.put(changeset, :action, :validate), else: changeset
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-lg space-y-10 p-6">
        <.header>
          {gettext("Account")}
          <:subtitle>{gettext("Manage your profile and your password")}</:subtitle>
        </.header>

        <.form
          for={@profile_form}
          id="profile_form"
          phx-change="validate_profile"
          phx-submit="save_profile"
        >
          <.input
            field={@profile_form[:first_name]}
            type="text"
            label={gettext("First name")}
            required
          />
          <.input field={@profile_form[:last_name]} type="text" label={gettext("Last name")} required />
          <UserComponents.avatar_field upload={@uploads.avatar} />
          <.input
            field={@profile_form[:username]}
            type="text"
            label={gettext("Username")}
            autocomplete="username"
            spellcheck="false"
            required
          />
          <.button class="btn btn-primary" phx-disable-with={gettext("Saving...")}>
            {gettext("Save profile")}
          </.button>
        </.form>

        <div class="divider"></div>

        <.form
          for={@password_form}
          id="password_form"
          phx-change="validate_password"
          phx-submit="save_password"
        >
          <.input
            field={@password_form[:current_password]}
            type="password"
            label={gettext("Current password")}
            autocomplete="current-password"
            required
          />
          <.input
            field={@password_form[:password]}
            type="password"
            label={gettext("New password")}
            autocomplete="new-password"
            required
          />
          <.input
            field={@password_form[:password_confirmation]}
            type="password"
            label={gettext("Confirm new password")}
            autocomplete="new-password"
            required
          />
          <.button class="btn btn-primary" phx-disable-with={gettext("Saving...")}>
            {gettext("Change password")}
          </.button>
        </.form>
      </div>
    </Layouts.app>
    """
  end
end
