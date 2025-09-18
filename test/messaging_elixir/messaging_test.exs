defmodule MessagingElixir.MessagingTest do
  use MessagingElixir.DataCase

  import MessagingElixir.MessagingFixtures

  alias MessagingElixir.Messaging
  alias MessagingElixir.Messaging.{Conversation, Message}
  alias MessagingElixir.Repo

  describe "send_sms/1" do
    test "stores outbound sms and queues delivery" do
      {:ok, message} = send_sms()

      assert %Message{} = message
      assert message.direction == "outbound"
      assert message.status == "queued"
      assert message.kind == "sms"
      assert message.sent_at == nil

      conversation = Messaging.get_conversation!(message.conversation_id)
      assert conversation.participants == ["+12015551234", "+18045559876"]

      updated = wait_for_status(message.id, "sent")
      assert updated.sent_at
    end

    test "validates payload" do
      {:error, changeset} = send_sms(%{"type" => "fax"})

      errors = MessagingElixirWeb.ChangesetJSON.errors(changeset)[:errors]
      assert Enum.any?(errors, &(&1[:field] == "type"))
    end

    test "marks message as failed when provider returns error" do
      with_dispatcher_providers(
        %{
          "sms" => MessagingElixir.Providers.TestError,
          "mms" => MessagingElixir.Providers.TestError,
          "email" => MessagingElixir.Providers.TestSuccess
        },
        fn ->
          {:ok, message} = send_sms()
          failed = wait_for_status(message.id, "failed")
          assert failed.metadata["provider_error"]["status"] == 500
        end
      )
    end
  end

  describe "send_email/1" do
    test "normalizes participant casing" do
      {:ok, message} =
        send_email(%{"from" => "USER@usehatchapp.com", "to" => "Contact@Example.com"})

      assert message.kind == "email"
      conversation = Messaging.get_conversation!(message.conversation_id)
      assert conversation.participants == ["contact@example.com", "user@usehatchapp.com"]
    end
  end

  describe "receive webhooks" do
    test "receive_sms_webhook/1 stores inbound message" do
      {:ok, message} = inbound_sms()

      assert message.direction == "inbound"
      assert message.status == "received"
      assert message.attachments == []
      assert message.provider_message_id == "provider-123"
    end

    test "receive_email_webhook/1 stores inbound email" do
      {:ok, message} = inbound_email(%{"attachments" => ["https://example.com/file.pdf"]})

      assert message.kind == "email"
      assert message.attachments == ["https://example.com/file.pdf"]
      assert message.sent_at
    end
  end

  describe "pagination" do
    test "list_conversations/1 returns meta information" do
      {:ok, sms} = send_sms()
      {:ok, _reply} = inbound_sms()

      {:ok, conversations, meta} = Messaging.list_conversations(%{"per_page" => "1"})

      assert [%Conversation{id: id}] = conversations
      assert id == sms.conversation_id
      assert meta.total_count == 1
      assert meta.total_pages == 1
      assert meta.page == 1
      assert meta.per_page == 1
    end

    test "list_messages/2 orders chronologically" do
      {:ok, outbound} = send_sms()
      future_timestamp = DateTime.utc_now() |> DateTime.add(60, :second) |> DateTime.to_iso8601()
      {:ok, _inbound} = inbound_sms(%{"timestamp" => future_timestamp})

      {:ok, messages, _meta} = Messaging.list_messages(outbound.conversation_id, %{})

      assert messages ==
               Enum.sort_by(messages, fn message ->
                 {message.sent_at || message.inserted_at, message.inserted_at}
               end)
    end
  end

  defp wait_for_status(message_id, expected_status, attempts \\ 10)

  defp wait_for_status(_message_id, _expected_status, 0),
    do: flunk("message status did not reach expected value")

  defp wait_for_status(message_id, expected_status, attempts) do
    Process.sleep(20)

    case Repo.get(Message, message_id) do
      %Message{status: ^expected_status} = message -> message
      _ -> wait_for_status(message_id, expected_status, attempts - 1)
    end
  end

  defp with_dispatcher_providers(providers, fun) do
    key = MessagingElixir.Messaging.Dispatcher

    original =
      Application.get_env(:messaging_elixir, key, %{})
      |> case do
        value when is_list(value) -> Enum.into(value, %{})
        value -> value
      end

    merged_providers = Map.merge(Map.get(original, :providers, %{}), providers)

    new_value =
      original
      |> Map.merge(%{
        providers: merged_providers,
        max_attempts: 1,
        backoff_ms: 0,
        mode: :sync
      })

    Application.put_env(:messaging_elixir, key, new_value)

    try do
      fun.()
    after
      Application.put_env(:messaging_elixir, key, original)
    end
  end
end
