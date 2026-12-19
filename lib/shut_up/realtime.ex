defmodule ShutUp.Realtime do
  @moduledoc """
  The single place that knows how realtime events are routed.

  Every user has a private PubSub topic. Contexts broadcast domain events to
  the users concerned (after the database transaction has committed) and
  LiveViews subscribe to their own topic. Nothing else builds topic names.
  """

  use Boundary, deps: [], exports: []

  @pubsub ShutUp.PubSub
  @presence_topic "presence:online"

  @typedoc "Events are plain tagged tuples, e.g. `{:message_created, message}`."
  @type event :: tuple()

  @doc "Subscribes the calling process to the private events of `user_id`."
  @spec subscribe(Ecto.UUID.t()) :: :ok | {:error, term()}
  def subscribe(user_id), do: Phoenix.PubSub.subscribe(@pubsub, user_topic(user_id))

  @doc "Sends `event` to every user in `user_ids` (duplicates are sent once)."
  @spec broadcast([Ecto.UUID.t()], event()) :: :ok
  def broadcast(user_ids, event) when is_list(user_ids) do
    user_ids
    |> Enum.uniq()
    |> Enum.each(&Phoenix.PubSub.broadcast(@pubsub, user_topic(&1), event))
  end

  @doc "Topic used to track which users are online."
  @spec presence_topic() :: String.t()
  def presence_topic, do: @presence_topic

  defp user_topic(user_id), do: "user:" <> user_id
end
