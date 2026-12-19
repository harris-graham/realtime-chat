defmodule ShutUp.Application do
  @moduledoc false

  use Boundary, top_level?: true, deps: [ShutUp.Repo, ShutUpWeb]

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      ShutUpWeb.Telemetry,
      ShutUp.Repo,
      {DNSCluster, query: Application.get_env(:shut_up, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: ShutUp.PubSub},
      ShutUpWeb.Presence,
      # Start to serve requests, typically the last entry
      ShutUpWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: ShutUp.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    ShutUpWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
