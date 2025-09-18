defmodule MessagingElixirWeb.WebhookControllerTest do
  use MessagingElixirWeb.ConnCase

  describe "POST /api/v1/webhooks/sms" do
    test "persists inbound sms", %{conn: conn} do
      payload = %{
        "from" => "+18045550000",
        "to" => "+12015550000",
        "type" => "sms",
        "messaging_provider_id" => "msg-1",
        "body" => "Hello",
        "attachments" => nil,
        "timestamp" => "2024-11-01T14:00:00Z"
      }

      conn = post(conn, ~p"/api/v1/webhooks/sms", payload)

      assert %{"received" => true, "message" => %{"direction" => "inbound"}} =
               json_response(conn, 200)
    end
  end

  describe "POST /api/v1/webhooks/email" do
    test "persists inbound email", %{conn: conn} do
      payload = %{
        "from" => "contact@example.com",
        "to" => "user@usehatchapp.com",
        "xillio_id" => "email-1",
        "body" => "<p>Hi</p>",
        "attachments" => [],
        "timestamp" => "2024-11-01T14:00:00Z"
      }

      conn = post(conn, ~p"/api/v1/webhooks/email", payload)
      assert %{"received" => true, "message" => %{"kind" => "email"}} = json_response(conn, 200)
    end
  end
end
