import Config

database_url = System.get_env("DATABASE_URL")

db_config =
  if database_url do
    [url: database_url]
  else
    [
      username: System.get_env("DB_USERNAME", "messaging_user"),
      password: System.get_env("DB_PASSWORD", "messaging_password"),
      hostname: System.get_env("DB_HOST", "127.0.0.1"),
      port: String.to_integer(System.get_env("DB_PORT", "55432")),
      database: System.get_env("DB_NAME", "messaging_service")
    ]
  end

config :messaging_elixir,
       MessagingElixir.Repo,
       Keyword.merge(db_config,
         stacktrace: true,
         show_sensitive_data_on_connection_error: true,
         pool_size: 10
       )

config :messaging_elixir, MessagingElixirWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("PORT") || "4000")],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "CX4VvEYPG1PiD4OhXgAvF43xSdKEa8RA0LjL7oB/HrfoDdOGLjAXTOVIsNGMch8g",
  watchers: []

config :messaging_elixir, dev_routes: true

config :logger, :default_formatter, format: "[$level] $message\n"
config :phoenix, :stacktrace_depth, 20
config :phoenix, :plug_init_mode, :runtime
