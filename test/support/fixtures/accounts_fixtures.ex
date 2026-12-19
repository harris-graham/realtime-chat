defmodule ShutUp.AccountsFixtures do
  @moduledoc """
  Test helpers for creating entities via the `ShutUp.Accounts` context.
  """

  use Boundary, top_level?: true, check: [in: false, out: false]

  import Ecto.Query

  alias ShutUp.Accounts
  alias ShutUp.Accounts.Scope

  def unique_username, do: "user#{System.unique_integer([:positive])}"
  def valid_user_password, do: "hello world!"

  def valid_user_attributes(attrs \\ %{}) do
    Enum.into(attrs, %{
      first_name: "Ada",
      last_name: "Lovelace",
      username: unique_username(),
      password: valid_user_password()
    })
  end

  def user_fixture(attrs \\ %{}) do
    {:ok, user} =
      attrs
      |> valid_user_attributes()
      |> Accounts.register_user()

    user
  end

  def user_scope_fixture, do: user_scope_fixture(user_fixture())
  def user_scope_fixture(user), do: Scope.for_user(user)

  def offset_user_token(token, amount_to_add, unit) do
    dt = DateTime.add(DateTime.utc_now(:second), amount_to_add, unit)

    ShutUp.Repo.update_all(
      from(ut in Accounts.UserToken, where: ut.token == ^token),
      set: [inserted_at: dt]
    )
  end
end
