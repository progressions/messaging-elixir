defmodule MessagingElixirWeb.WebhookController do
  use MessagingElixirWeb, :controller

  alias MessagingElixir.Messaging
  alias MessagingElixirWeb.MessageJSON

  action_fallback MessagingElixirWeb.FallbackController

  def sms(conn, params) do
    with {:ok, message} <- Messaging.receive_sms_webhook(params) do
      conn
      |> put_status(:ok)
      |> json(%{received: true, message: MessageJSON.message_resource(message)})
    end
  end

  def email(conn, params) do
    with {:ok, message} <- Messaging.receive_email_webhook(params) do
      conn
      |> put_status(:ok)
      |> json(%{received: true, message: MessageJSON.message_resource(message)})
    end
  end
end
