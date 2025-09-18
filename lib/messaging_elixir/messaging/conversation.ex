defmodule MessagingElixir.Messaging.Conversation do
  use Ecto.Schema
  import Ecto.Changeset

  alias MessagingElixir.Messaging.Message

  schema "conversations" do
    field :conversation_key, :string
    field :participants, {:array, :string}
    field :last_message_at, :utc_datetime_usec

    has_many :messages, Message

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(conversation, attrs) do
    conversation
    |> cast(attrs, [:conversation_key, :participants, :last_message_at])
    |> validate_required([:conversation_key, :participants, :last_message_at])
    |> validate_length(:participants, min: 2)
    |> unique_constraint(:conversation_key)
  end
end
