defmodule ShutUpWeb.Plugs.Uploads do
  @moduledoc """
  Serves uploaded avatars and message pictures from `ShutUp.Media.root_dir/0`.

  The directory is resolved on every request because it is runtime
  configuration, unlike `Plug.Static`'s compile-time `:from` option. Responses
  are marked `nosniff` so a file can never be reinterpreted as HTML.
  """

  @behaviour Plug

  import Plug.Conn

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    static_opts =
      Plug.Static.init(
        at: "/uploads",
        from: ShutUp.Media.root_dir(),
        only: ~w(avatars messages),
        gzip: false
      )

    conn
    |> put_resp_header("x-content-type-options", "nosniff")
    |> Plug.Static.call(static_opts)
  end
end
