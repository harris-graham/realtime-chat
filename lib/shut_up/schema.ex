defmodule ShutUp.Schema do
  @moduledoc """
  Base module for every Ecto schema in the application.

  Centralises the conventions shared by all tables: binary (UUID) primary and
  foreign keys and second-precision UTC timestamps.

      defmodule ShutUp.Chat.Message do
        use ShutUp.Schema
        ...
      end
  """

  use Boundary, top_level?: true, check: [in: true, out: false]

  defmacro __using__(_opts) do
    quote do
      use Ecto.Schema
      import Ecto.Changeset

      @primary_key {:id, :binary_id, autogenerate: true}
      @foreign_key_type :binary_id
      @timestamps_opts [type: :utc_datetime]
    end
  end
end
