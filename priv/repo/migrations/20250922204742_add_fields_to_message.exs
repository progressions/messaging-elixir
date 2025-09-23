defmodule MessagingElixir.Repo.Migrations.AddFieldsToMessage do
  use Ecto.Migration

  def change do
    alter table(:messages) do
      add :delivered_at, :utc_datetime_usec, null: true
      add :read_at, :utc_datetime_usec, null: true
      add :failure_reason, :string, null: true
    end
  end
end
