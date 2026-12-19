defmodule ShutUpWeb.Presence do
  @moduledoc """
  Tracks which users are online.

  A user is online as long as at least one of their LiveViews is connected, so
  several tabs or devices are handled correctly.
  """

  use Phoenix.Presence, otp_app: :shut_up, pubsub_server: ShutUp.PubSub

  alias ShutUp.Realtime

  @doc "Marks `user_id` as online for the calling process."
  @spec track_user(Ecto.UUID.t()) :: :ok
  def track_user(user_id) do
    {:ok, _ref} = track(self(), Realtime.presence_topic(), user_id, %{})
    :ok
  end

  @doc "Subscribes the calling process to online/offline changes."
  @spec subscribe() :: :ok | {:error, term()}
  def subscribe, do: Phoenix.PubSub.subscribe(ShutUp.PubSub, Realtime.presence_topic())

  @doc "The set of user ids that are currently online."
  @spec online_user_ids() :: MapSet.t(Ecto.UUID.t())
  def online_user_ids do
    Realtime.presence_topic() |> list() |> Map.keys() |> MapSet.new()
  end
end
