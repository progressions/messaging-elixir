defmodule MessagingElixir.MessagingFixtures do
  @moduledoc false

  alias MessagingElixir.Messaging

  def sms_payload(attrs \\ %{}) do
    Map.merge(
      %{
        "from" => "+12015551234",
        "to" => "+18045559876",
        "type" => "sms",
        "body" => "hello",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "attachments" => []
      },
      attrs
    )
  end

  def email_payload(attrs \\ %{}) do
    Map.merge(
      %{
        "from" => "user@usehatchapp.com",
        "to" => "contact@example.com",
        "body" => "<p>Hello</p>",
        "attachments" => [],
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      },
      attrs
    )
  end

  def send_sms(attrs \\ %{}) do
    attrs
    |> sms_payload()
    |> Messaging.send_sms()
  end

  def send_email(attrs \\ %{}) do
    attrs
    |> email_payload()
    |> Messaging.send_email()
  end

  def inbound_sms(attrs \\ %{}) do
    default = %{
      "from" => "+18045559876",
      "to" => "+12015551234",
      "type" => "sms",
      "messaging_provider_id" => "provider-123",
      "body" => "reply",
      "attachments" => nil,
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
    }

    default
    |> Map.merge(attrs)
    |> Messaging.receive_sms_webhook()
  end

  def inbound_email(attrs \\ %{}) do
    default = %{
      "from" => "contact@example.com",
      "to" => "user@usehatchapp.com",
      "xillio_id" => "email-123",
      "body" => "<p>Reply</p>",
      "attachments" => [],
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
    }

    default
    |> Map.merge(attrs)
    |> Messaging.receive_email_webhook()
  end
end
