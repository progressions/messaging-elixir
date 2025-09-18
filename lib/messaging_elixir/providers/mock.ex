defmodule MessagingElixir.Providers.Mock do
  @moduledoc """
  Mock provider used by default for outbound message delivery.
  """

  @behaviour MessagingElixir.Providers.Provider

  alias MessagingElixir.Messaging.Message

  @impl true
  def send_message(%Message{} = _message) do
    # Simulate a small delay to mimic network latency
    Process.sleep(Application.get_env(:messaging_elixir, __MODULE__, 50))

    {:ok,
     %{
       provider_message_id: Ecto.UUID.generate(),
       sent_at: DateTime.utc_now()
     }}
  end
end
