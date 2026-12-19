defmodule ShutUp.Repo.Migrations.CreateSocialTables do
  use Ecto.Migration

  def change do
    create table(:invitations) do
      add :sender_id, references(:users, on_delete: :delete_all), null: false
      add :recipient_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:invitations, [:sender_id, :recipient_id])
    create index(:invitations, [:recipient_id])

    create constraint(:invitations, :sender_differs_from_recipient,
             check: "sender_id <> recipient_id"
           )

    # A friendship is stored once, with the lower id first, so a pair of users
    # can never be recorded twice (once per direction).
    create table(:friendships) do
      add :user_a_id, references(:users, on_delete: :delete_all), null: false
      add :user_b_id, references(:users, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:friendships, [:user_a_id, :user_b_id])
    create index(:friendships, [:user_b_id])
    create constraint(:friendships, :ordered_pair, check: "user_a_id < user_b_id")
  end
end
