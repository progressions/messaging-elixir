defmodule MessagingElixirWeb.StatusWebhookControllerTest do
  use MessagingElixirWeb.ConnCase

  import MessagingElixir.MessagingFixtures

  alias MessagingElixir.{Repo, Messaging.Message}

  describe "POST /api/v1/webhooks/status" do
    test "advances an outbound message from sent to delivered", %{conn: conn} do
      {:ok, message} = send_sms()

      message =
        message
        |> Message.changeset(%{status: "sent", provider_message_id: "SM123"})
        |> Repo.update!()

      payload = %{
        "provider" => "twilio",
        "MessageSid" => "SM123",
        "MessageStatus" => "delivered"
      }

      conn = post(conn, "/api/v1/webhooks/status", payload)
      response = json_response(conn, 200)
      assert response["status"] == "delivered"

      reloaded = Repo.get!(Message, message.id)
      assert reloaded.status == "delivered"
      assert reloaded.delivered_at
      refute reloaded.failure_reason
    end

    test "rejects an illegal transition", %{conn: conn} do
      {:ok, message} = send_sms()

      message =
        message
        |> Message.changeset(%{status: "failed", provider_message_id: "SM456"})
        |> Repo.update!()

      payload = %{
        "provider" => "twilio",
        "MessageSid" => "SM456",
        "MessageStatus" => "sent"
      }

      conn = post(conn, "/api/v1/webhooks/status", payload)
      assert json_response(conn, 422)

      assert Repo.get!(Message, message.id).status == "failed"
    end
  end
end
