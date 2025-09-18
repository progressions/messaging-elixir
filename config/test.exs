import Config

database_url = System.get_env("TEST_DATABASE_URL") || System.get_env("DATABASE_URL")

db_config =
  if database_url do
    [url: database_url]
  else
    [
      username: System.get_env("DB_USERNAME", "messaging_user"),
      password: System.get_env("DB_PASSWORD", "messaging_password"),
      hostname: System.get_env("DB_HOST", "127.0.0.1"),
      port: String.to_integer(System.get_env("DB_PORT", "55432")),
      database:
        System.get_env(
          "DB_NAME",
          "messaging_service_test" <> (System.get_env("MIX_TEST_PARTITION") || "")
        )
    ]
  end

config :messaging_elixir,
       MessagingElixir.Repo,
       Keyword.merge(db_config,
         pool: Ecto.Adapters.SQL.Sandbox,
         pool_size: System.schedulers_online() * 2
       )

config :messaging_elixir, MessagingElixirWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "7TCBMAdslJJ+ud26f0tr6/5rLAwCUIIrburVp8PRcIea2bnzSbnQrOCW5MU8nHST",
  server: false

config :logger, level: :warning
config :phoenix, :plug_init_mode, :runtime
