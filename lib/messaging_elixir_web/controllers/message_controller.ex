defmodule MessagingElixirWeb.MessageController do
  use MessagingElixirWeb, :controller

  alias MessagingElixir.Messaging
  alias MessagingElixirWeb.MessageJSON

  action_fallback MessagingElixirWeb.FallbackController

  def send_sms(conn, params) do
    with {:ok, message} <- Messaging.send_sms(params) do
      conn
      |> put_status(:accepted)
      |> put_view(MessageJSON)
      |> render(:show, message: message)
    end
  end

  def send_email(conn, params) do
    with {:ok, message} <- Messaging.send_email(params) do
      conn
      |> put_status(:accepted)
      |> put_view(MessageJSON)
      |> render(:show, message: message)
    end
  end
end
