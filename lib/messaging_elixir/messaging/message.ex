defmodule MessagingElixir.Messaging.Message do
  use Ecto.Schema
  import Ecto.Changeset

  alias MessagingElixir.Messaging.Conversation

  @kinds ~w(sms mms email)
  @directions ~w(inbound outbound)
  @statuses ~w(queued received sent delivered read failed permanently_failed)

  schema "messages" do
    field :kind, :string
    field :direction, :string
    field :status, :string
    field :provider_message_id, :string
    field :from, :string
    field :to, :string
    field :body, :string
    field :attachments, {:array, :string}, default: []
    field :metadata, :map, default: %{}
    field :sent_at, :utc_datetime_usec
    field :delivered_at, :utc_datetime_usec
    field :failure_reason, :string

    belongs_to :conversation, Conversation

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(message, attrs) do
    message
    |> cast(attrs, [
      :conversation_id,
      :kind,
      :direction,
      :status,
      :provider_message_id,
      :from,
      :to,
      :body,
      :attachments,
      :metadata,
      :sent_at
    ])
    |> validate_required([:conversation_id, :kind, :direction, :status, :from, :to])
    |> validate_inclusion(:kind, @kinds)
    |> validate_inclusion(:direction, @directions)
    |> validate_inclusion(:status, @statuses)
    |> validate_metadata()
    |> validate_attachments()
    |> foreign_key_constraint(:conversation_id)
  end

  defp validate_metadata(changeset) do
    case fetch_field(changeset, :metadata) do
      {_, nil} -> put_change(changeset, :metadata, %{})
      {_, map} when is_map(map) -> changeset
      _ -> add_error(changeset, :metadata, "must be a map")
    end
  end

  defp validate_attachments(changeset) do
    case fetch_field(changeset, :attachments) do
      {_, nil} -> put_change(changeset, :attachments, [])
      {_, list} when is_list(list) -> changeset
      _ -> add_error(changeset, :attachments, "must be a list of URLs")
    end
  end
end
