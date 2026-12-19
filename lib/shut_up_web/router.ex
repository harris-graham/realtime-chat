defmodule ShutUpWeb.Router do
  use ShutUpWeb, :router

  import ShutUpWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ShutUpWeb.Layouts, :root}
    plug :protect_from_forgery

    # Content-Security-Policy: no inline script or style is allowed, everything
    # is served from our own origin. `data:` and `blob:` images cover icon
    # masks and upload previews; `ws:`/`wss:` is the LiveView socket. (It has
    # to be a literal here so that Sobelow can see it.)
    plug :put_secure_browser_headers, %{
      "content-security-policy" =>
        "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data: blob:; connect-src 'self' ws: wss:; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'"
    }

    plug :fetch_current_scope_for_user
  end

  # Enable LiveDashboard in development
  if Application.compile_env(:shut_up, :dev_routes) do
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: ShutUpWeb.Telemetry
    end
  end

  ## Signed-in area

  scope "/", ShutUpWeb do
    pipe_through [:browser, :require_authenticated_user]

    live_session :require_authenticated_user,
      on_mount: [{ShutUpWeb.UserAuth, :require_authenticated}] do
      live "/", ChatLive, :index
      live "/users/settings", UserLive.Settings, :edit
    end
  end

  ## Public area

  scope "/", ShutUpWeb do
    pipe_through [:browser]

    live_session :current_user,
      on_mount: [{ShutUpWeb.UserAuth, :mount_current_scope}] do
      live "/users/register", UserLive.Registration, :new
      live "/users/log-in", UserLive.Login, :new
    end

    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end
end
