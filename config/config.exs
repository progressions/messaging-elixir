# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :messaging_elixir,
  ecto_repos: [MessagingElixir.Repo],
  generators: [timestamp_type: :utc_datetime]

# Configures the endpoint
config :messaging_elixir, MessagingElixirWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [json: MessagingElixirWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: MessagingElixir.PubSub,
  live_view: [signing_salt: "CIhW+7G8"]

# Configures Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

config :messaging_elixir, MessagingElixir.Messaging.Dispatcher,
  providers: %{
    "sms" => MessagingElixir.Providers.Mock,
    "mms" => MessagingElixir.Providers.Mock,
    "email" => MessagingElixir.Providers.Mock
  },
  max_attempts: 3,
  backoff_ms: 200,
  task_supervisor: MessagingElixir.Messaging.TaskSupervisor,
  mode: :async

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
