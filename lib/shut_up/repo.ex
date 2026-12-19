defmodule ShutUp.Repo do
  @moduledoc """
  The Ecto repository. Only context modules may use it.
  """

  use Boundary, top_level?: true, deps: [], exports: []

  use Ecto.Repo,
    otp_app: :shut_up,
    adapter: Ecto.Adapters.Postgres
end
