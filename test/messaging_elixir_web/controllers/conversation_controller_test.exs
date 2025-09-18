defmodule MessagingElixirWeb.ConversationControllerTest do
  use MessagingElixirWeb.ConnCase

  import MessagingElixir.MessagingFixtures

  setup _context do
    {:ok, sms} = send_sms()
    {:ok, _inbound} = inbound_sms()
    {:ok, email} = send_email()
    %{sms: sms, email: email}
  end

  describe "GET /api/v1/conversations" do
    test "returns conversations with pagination headers", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/conversations")
      conversations = json_response(conn, 200)

      assert length(conversations) >= 2
      assert Plug.Conn.get_resp_header(conn, "x-total-count") != []
      assert Plug.Conn.get_resp_header(conn, "x-total-pages") != []
      assert Plug.Conn.get_resp_header(conn, "x-page") == ["1"]
      assert Plug.Conn.get_resp_header(conn, "x-per-page") == ["20"]
    end
  end

  describe "GET /api/v1/conversations/:id/messages" do
    test "returns messages for the conversation", %{conn: conn, sms: sms} do
      conn = get(conn, ~p"/api/v1/conversations/#{sms.conversation_id}/messages")
      messages = json_response(conn, 200)

      assert Enum.any?(messages, &(&1["id"] == sms.id))

      assert Plug.Conn.get_resp_header(conn, "x-total-count") == [
               Integer.to_string(length(messages))
             ]
    end
  end
end
