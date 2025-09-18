defmodule MessagingElixirWeb.MessageControllerTest do
  use MessagingElixirWeb.ConnCase

  import MessagingElixir.MessagingFixtures

  alias MessagingElixir.Messaging

  describe "POST /api/v1/messages/sms" do
    test "queues an outbound sms", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/messages/sms", sms_payload())

      assert %{
               "id" => id,
               "status" => "queued",
               "kind" => "sms",
               "direction" => "outbound"
             } = json_response(conn, 202)

      assert %Messaging.Message{} = Messaging.get_message!(id)
    end

    test "returns validation errors", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/messages/sms", %{})

      assert %{"errors" => errors} = json_response(conn, 422)
      assert Enum.any?(errors, &(&1["field"] == "from"))
      assert Enum.any?(errors, &(&1["field"] == "type"))
    end
  end

  describe "POST /api/v1/messages/email" do
    test "queues an outbound email", %{conn: conn} do
      conn =
        post(
          conn,
          ~p"/api/v1/messages/email",
          email_payload(%{"attachments" => ["https://example.com/doc.pdf"]})
        )

      assert %{"kind" => "email", "attachments" => ["https://example.com/doc.pdf"]} =
               json_response(conn, 202)
    end
  end
end
