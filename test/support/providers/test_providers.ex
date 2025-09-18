defmodule MessagingElixir.Providers.TestSuccess do
  @behaviour MessagingElixir.Providers.Provider

  alias MessagingElixir.Messaging.Message

  @impl true
  def send_message(%Message{} = _message) do
    {:ok,
     %{
       provider_message_id: "test-success",
       sent_at: DateTime.utc_now()
     }}
  end
end

defmodule MessagingElixir.Providers.TestError do
  @behaviour MessagingElixir.Providers.Provider

  alias MessagingElixir.Messaging.Message

  @impl true
  def send_message(%Message{} = _message) do
    {:error, %{status: 500, reason: "test failure"}}
  end
end
