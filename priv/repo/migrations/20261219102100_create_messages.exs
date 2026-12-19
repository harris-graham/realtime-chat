defmodule ShutUp.Repo.Migrations.CreateMessages do
  use Ecto.Migration

  def change do
    create table(:messages) do
      add :friendship_id, references(:friendships, on_delete: :delete_all), null: false
      add :sender_id, references(:users, on_delete: :delete_all), null: false
      add :body, :text
      add :image_path, :string

      # Microsecond precision keeps messages sent in the same second ordered.
      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create index(:messages, [:friendship_id, :inserted_at])

    create constraint(:messages, :body_or_image,
             check: "body IS NOT NULL OR image_path IS NOT NULL"
           )
  end
end
