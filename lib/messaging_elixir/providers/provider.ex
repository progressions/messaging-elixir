defmodule MessagingElixir.Providers.Provider do
  @moduledoc """
  Behaviour for outbound messaging providers.
  """

  alias MessagingElixir.Messaging.Message

  @callback send_message(Message.t()) ::
              {:ok, %{provider_message_id: String.t() | nil, sent_at: DateTime.t()}}
              | {:error, map()}
end
