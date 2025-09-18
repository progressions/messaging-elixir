defmodule MessagingElixir.Repo do
  use Ecto.Repo,
    otp_app: :messaging_elixir,
    adapter: Ecto.Adapters.Postgres
end
