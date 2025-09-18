defmodule MessagingElixir.Repo.Migrations.CreateConversations do
  use Ecto.Migration

  def change do
    create table(:conversations) do
      add :conversation_key, :string, null: false
      add :participants, {:array, :string}, null: false
      add :last_message_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:conversations, [:conversation_key])
    create index(:conversations, [:last_message_at])
  end
end
