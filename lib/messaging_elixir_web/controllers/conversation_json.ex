defmodule MessagingElixirWeb.ConversationJSON do
  @moduledoc false

  alias MessagingElixir.Messaging.Conversation

  def index(%{conversations: conversations}) do
    Enum.map(conversations, &conversation_resource/1)
  end

  def conversation_resource(%Conversation{} = conversation) do
    %{
      id: conversation.id,
      participants: conversation.participants,
      last_message_at: encode_datetime(conversation.last_message_at)
    }
  end

  defp encode_datetime(nil), do: nil
  defp encode_datetime(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
end
