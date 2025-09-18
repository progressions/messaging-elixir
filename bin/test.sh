#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

RUN_HTTP=0
HTTP_ONLY=0
ARGS=()

while (($#)); do
  case "$1" in
    --http-only)
      HTTP_ONLY=1
      shift
      ;;
    --http)
      RUN_HTTP=1
      shift
      ;;
    *)
      ARGS+=("$1")
      shift
      ;;
  esac
done

run_http_tests() {
  local port="${PORT:-8080}"
  local base_url="${BASE_URL:-http://localhost:${port}}"
  local content_type="Content-Type: application/json"

  echo "=== HTTP smoke tests against ${base_url} ==="

  curl_post() {
    local path="$1"
    local body="$2"
    curl -sS -X POST "${base_url}${path}" \
      -H "${content_type}" \
      -d "${body}" \
      -w "\nStatus: %{http_code}\n\n"
  }

  curl_get() {
    local path="$1"
    curl -sS -X GET "${base_url}${path}" \
      -H "${content_type}" \
      -w "\nStatus: %{http_code}\n\n"
  }

  echo "1. Outbound SMS"
  curl_post "/api/v1/messages/sms" '{
    "from": "+12016661234",
    "to": "+18045551234",
    "type": "sms",
    "body": "Hello! This is a test SMS message.",
    "attachments": null,
    "timestamp": "2024-11-01T14:00:00Z"
  }'

  echo "2. Outbound MMS"
  curl_post "/api/v1/messages/sms" '{
    "from": "+12016661234",
    "to": "+18045551234",
    "type": "mms",
    "body": "Hello! This is a test MMS message with attachment.",
    "attachments": ["https://example.com/image.jpg"],
    "timestamp": "2024-11-01T14:00:00Z"
  }'

  echo "3. Outbound email"
  curl_post "/api/v1/messages/email" '{
    "from": "user@usehatchapp.com",
    "to": "contact@gmail.com",
    "body": "Hello! This is a test email message with <b>HTML</b> formatting.",
    "attachments": ["https://example.com/document.pdf"],
    "timestamp": "2024-11-01T14:00:00Z"
  }'

  echo "4. Inbound SMS webhook"
  curl_post "/api/v1/webhooks/sms" '{
    "from": "+18045551234",
    "to": "+12016661234",
    "type": "sms",
    "messaging_provider_id": "message-1",
    "body": "This is an incoming SMS message",
    "attachments": null,
    "timestamp": "2024-11-01T14:00:00Z"
  }'

  echo "5. Inbound MMS webhook"
  curl_post "/api/v1/webhooks/sms" '{
    "from": "+18045551234",
    "to": "+12016661234",
    "type": "mms",
    "messaging_provider_id": "message-2",
    "body": "This is an incoming MMS message",
    "attachments": ["https://example.com/received-image.jpg"],
    "timestamp": "2024-11-01T14:00:00Z"
  }'

  echo "6. Inbound email webhook"
  curl_post "/api/v1/webhooks/email" '{
    "from": "contact@gmail.com",
    "to": "user@usehatchapp.com",
    "xillio_id": "message-3",
    "body": "<html><body>This is an incoming email with <b>HTML</b> content</body></html>",
    "attachments": ["https://example.com/received-document.pdf"],
    "timestamp": "2024-11-01T14:00:00Z"
  }'

  echo "7. List conversations"
  curl_get "/api/v1/conversations"

  echo "8. List messages for first conversation"
  local conv_json conv_id
  conv_json=$(curl -sS -X GET "${base_url}/api/v1/conversations" -H "${content_type}")
  if command -v jq >/dev/null 2>&1; then
    conv_id=$(printf '%s' "$conv_json" | jq -r '.[0].id // empty')
  else
    conv_id=$(printf '%s' "$conv_json" | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' | head -n1)
  fi

  if [ -z "$conv_id" ]; then
    echo "No conversations found; creating bootstrap conversation via SMS"
    curl_post "/api/v1/messages/sms" '{
      "from": "+12016661234",
      "to": "+18045551234",
      "type": "sms",
      "body": "Bootstrap conversation",
      "attachments": null,
      "timestamp": "2024-11-01T14:00:00Z"
    }' >/dev/null
    conv_json=$(curl -sS -X GET "${base_url}/api/v1/conversations" -H "${content_type}")
    if command -v jq >/dev/null 2>&1; then
      conv_id=$(printf '%s' "$conv_json" | jq -r '.[0].id // empty')
    else
      conv_id=$(printf '%s' "$conv_json" | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' | head -n1)
    fi
  fi

  conv_id=${conv_id:-1}
  echo "Using conversation ID: ${conv_id}"
  curl_get "/api/v1/conversations/${conv_id}/messages"

  echo "=== HTTP smoke tests complete ==="
}

if (( HTTP_ONLY )); then
  run_http_tests
  exit 0
fi

export MIX_ENV=test
mix ecto.create --quiet
mix ecto.migrate --quiet
if ((${#ARGS[@]} > 0)); then
  mix test "${ARGS[@]}"
else
  mix test
fi

if (( RUN_HTTP )); then
  run_http_tests
fi
