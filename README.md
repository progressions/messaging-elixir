# Messaging Service (Elixir)

Phoenix implementation of the Hatch messaging interview project. The service exposes a unified API for SMS/MMS and email messaging, persists messages and conversations in PostgreSQL, and simulates outbound delivery via configurable providers.

## Prerequisites

- Elixir & Phoenix tooling (`mix`, `iex`)
- PostgreSQL (default configuration matches the provided `docker-compose.yml`: host `127.0.0.1`, port `55432`, database/user/password `messaging_service` / `messaging_user` / `messaging_password` (tests use `messaging_service_test`))

Environment variables:

- `DATABASE_URL` – optional full connection string. Overrides the host/user/password settings below.
- `DB_HOST`, `DB_PORT`, `DB_USERNAME`, `DB_PASSWORD`, `DB_NAME` – optional overrides for individual connection settings.

## Getting Started

```bash
make setup              # start Postgres (docker) and run migrations
./bin/start.sh         # runs migrations then boots on PORT (default 8080)
```

Alternatively you can work directly with mix:

```bash
MIX_ENV=dev mix setup   # install deps, create/migrate
mix phx.server          # starts the HTTP server (respects $PORT)
```

## Testing

```bash
./bin/test.sh          # runs mix tests (default)
./bin/test.sh --http-only  # run the HTTP smoke tests against a running server
```

## API Overview

All endpoints are JSON and live under `/api/v1`. The helper scripts (`bin/test.sh --http-only`) mirror the example payloads below.

| Method | Path | Description |
| --- | --- | --- |
| `POST` | `/api/v1/messages/sms` | Queue outbound SMS/MMS (`type` = `sms` or `mms`). |
| `POST` | `/api/v1/messages/email` | Queue outbound email. |
| `POST` | `/api/v1/webhooks/sms` | Ingest inbound SMS/MMS webhooks. |
| `POST` | `/api/v1/webhooks/email` | Ingest inbound email webhooks. |
| `GET` | `/api/v1/conversations` | Paginated conversation listing with metadata headers. |
| `GET` | `/api/v1/conversations/:id/messages` | Paginated messages for a conversation. |

Pagination headers follow the README spec (`X-Total-Count`, `X-Total-Pages`, `X-Page`, `X-Per-Page`, optional `Link`). Error responses return `422` with `[{field, message}]` tuples.

Outbound sends respond with `202 Accepted` and `status: "queued"`. Delivery is simulated asynchronously via a configurable provider dispatch pipeline that retries transient (`429`, `500`) errors with simple backoff.

## Configuration

Dispatcher/provider behaviour can be customized in `config/config.exs` or per-environment config files. By default, a mock provider generates provider IDs and marks messages as sent. Tests override this with deterministic providers defined in `test/support/providers`.

## Useful Mix Tasks

- `mix ecto.create`, `mix ecto.migrate`, `mix ecto.reset`
- `mix format`

See `mix.exs` for additional aliases (`mix setup`, `mix precommit`, etc.).
