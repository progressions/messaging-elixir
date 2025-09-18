defmodule MessagingElixirWeb.MessageJSON do
  @moduledoc false

  alias MessagingElixir.Messaging.Message

  def show(%{message: message}) do
    message_resource(message)
  end

  def list(%{messages: messages}) do
    Enum.map(messages, &message_resource/1)
  end

  def message_resource(%Message{} = message) do
    %{
      id: message.id,
      conversation_id: message.conversation_id,
      kind: message.kind,
      direction: message.direction,
      status: message.status,
      from: message.from,
      to: message.to,
      body: message.body,
      attachments: message.attachments || [],
      sent_at: encode_datetime(message.sent_at)
    }
  end

  defp encode_datetime(nil), do: nil
  defp encode_datetime(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
end
