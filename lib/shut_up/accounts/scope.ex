defmodule ShutUp.Accounts.Scope do
  @moduledoc """
  Identifies who is calling a context function.

  Every public context function takes a scope as its first argument and only
  ever acts on behalf of `scope.user`, so authorization cannot be skipped by a
  caller forgetting to check ownership.
  """

  alias ShutUp.Accounts.User

  defstruct user: nil

  @type t :: %__MODULE__{user: User.t() | nil}

  @doc "Creates a scope for the given user, or `nil` when there is no user."
  @spec for_user(User.t() | nil) :: t() | nil
  def for_user(%User{} = user), do: %__MODULE__{user: user}
  def for_user(nil), do: nil
end
