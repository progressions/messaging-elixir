defmodule MessagingElixirWeb.Router do
  use MessagingElixirWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api/v1", MessagingElixirWeb do
    pipe_through :api

    post "/messages/sms", MessageController, :send_sms
    post "/messages/email", MessageController, :send_email

    post "/webhooks/sms", WebhookController, :sms
    post "/webhooks/email", WebhookController, :email

    post "/webhooks/status", StatusWebhookController, :receive_status_update

    get "/conversations", ConversationController, :index
    get "/conversations/:id/messages", ConversationController, :messages
  end

  # Enable LiveDashboard in development
  if Application.compile_env(:messaging_elixir, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through [:fetch_session, :protect_from_forgery]

      live_dashboard "/dashboard", metrics: MessagingElixirWeb.Telemetry
    end
  end
end
