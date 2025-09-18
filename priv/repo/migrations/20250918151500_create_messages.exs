defmodule MessagingElixir.Repo.Migrations.CreateMessages do
  use Ecto.Migration

  def change do
    create table(:messages) do
      add :kind, :string, null: false
      add :direction, :string, null: false
      add :status, :string, null: false
      add :provider_message_id, :string
      add :from, :string, null: false
      add :to, :string, null: false
      add :body, :text
      add :attachments, {:array, :string}, null: false, default: []
      add :metadata, :map, null: false, default: %{}
      add :sent_at, :utc_datetime_usec
      add :conversation_id, references(:conversations, on_delete: :nothing), null: false

      timestamps(type: :utc_datetime)
    end

    create index(:messages, [:conversation_id])
    create index(:messages, [:kind])
    create index(:messages, [:direction])
    create index(:messages, [:status])
    create index(:messages, [:sent_at])
  end
end
