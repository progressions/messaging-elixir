defmodule MessagingElixirWeb.StatusWebhookController do
  use MessagingElixirWeb, :controller
  action_fallback MessagingElixirWeb.FallbackController

  alias MessagingElixir.{Repo, Messaging.Message}
  alias MessagingElixirWeb.MessageJSON

  @internal_statuses %{
    "delivered" => "delivered",
    "delivery.confirmed" => "delivered",
    "read" => "read",
    "opened" => "read",
    "permanent_failure" => "permanently_failed",
    "bounce" => "permanently_failed",
    "failed" => "failed"
  }

  @allowed_transitions %{
    "queued" => ~w(queued sent failed permanently_failed),
    "sent" => ~w(sent delivered failed permanently_failed),
    "delivered" => ~w(delivered read),
    "received" => ~w(received read),
    "read" => ~w(read),
    "failed" => ~w(failed),
    "permanently_failed" => ~w(permanently_failed)
  }

  # POST /api/v1/webhooks/status/:provider
  def receive_status_update(conn, %{"provider" => provider} = params) do
    with {:ok, _signature} <- verify_webhook_signature(conn, provider),
         {:ok, status_data} <- parse_status_payload(params, provider),
         {:ok, message} <- update_message_status(status_data) do
      conn
      |> put_status(:ok)
      |> put_view(MessageJSON)
      |> render(:show, message: message)
    else
      {:error, :invalid_status_transition} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "invalid status transition"})

      {:error, :not_found} ->
        send_resp(conn, :not_found, "")

      {:error, _reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "invalid payload"})
    end
  end

  # TODO: replace stubbed signature auth with real
  defp verify_webhook_signature(_conn, _provider), do: {:ok, :not_verified}

  defp parse_status_payload(params, provider) do
    case provider do
      "twilio" -> parse_twilio(params)
      "sendgrid" -> parse_sendgrid(params)
      _ -> {:error, :unknown_provider}
    end
  end

  defp parse_twilio(%{"MessageSid" => sid, "MessageStatus" => status} = params) do
    {:ok,
     %{
       provider_message_id: sid,
       status: map_status(status),
       # twilio payloads don't include a timestamp, fall back to default
       occurred_at: parse_timestamp(nil),
       metadata: %{
         "smtp_code" => params["smtp-id"],
         "reason" => params["reason"]
       }
     }}
  end

  defp parse_sendgrid(%{"sg_message_id" => sid, "event" => event} = params) do
    {:ok,
     %{
       provider_message_id: sid,
       status: map_status(event),
       occurred_at: parse_timestamp(params["timestamp"]),
       metadata: %{
         "smtp_code" => params["smtp-id"],
         "reason" => params["reason"]
       }
     }}
  end

  @spec update_message_status(map()) ::
          {:ok, %Message{}} | {:error, :not_found | :invalid_status | Ecto.Changeset.t()}
  defp update_message_status(%{provider_message_id: provider_id} = status_data)
       when is_binary(provider_id) do
    case Repo.get_by(Message, provider_message_id: provider_id) do
      nil ->
        {:error, :not_found}

      %Message{} = message ->
        apply_status_update(message, status_data)
    end
  end

  defp update_message_status(_), do: {:error, :invalid_payload}

  defp apply_status_update(%Message{} = message, %{status: status} = attrs) do
    if status in Map.get(@allowed_transitions, message.status, []) do
      reason = attrs[:failure_reason] || get_in(attrs, [:metadata, "reason"])

      changes =
        message
        |> Message.changeset(%{status: status})
        |> put_timestamp_fields(status, attrs[:occurred_at])
        |> put_failure_reason(status, reason)

      Repo.update(changes)
    else
      {:error, :invalid_status_transition}
    end
  end

  defp put_timestamp_fields(changeset, "sent", occurred_at) do
    if is_nil(Ecto.Changeset.get_field(changeset, :sent_at)) do
      Ecto.Changeset.put_change(changeset, :sent_at, occurred_at)
    else
      changeset
    end
  end

  defp put_timestamp_fields(changeset, "delivered", occurred_at) do
    changeset
    |> put_timestamp_fields("sent", occurred_at)
    |> Ecto.Changeset.put_change(:delivered_at, occurred_at)
  end

  defp put_timestamp_fields(changeset, "read", occurred_at) do
    changeset
    |> put_timestamp_fields("delivered", occurred_at)
    |> Ecto.Changeset.put_change(:read_at, occurred_at)
  end

  defp put_timestamp_fields(changeset, _status, _occurred_at), do: changeset

  defp put_failure_reason(changeset, status, reason)
       when status in ["failed", "permanently_failed"] and reason do
    Ecto.Changeset.put_change(changeset, :failure_reason, reason)
  end

  defp put_failure_reason(changeset, _status, _reason), do: changeset

  defp map_status(status) do
    Map.get(@internal_statuses, status, "sent")
  end

  defp parse_timestamp(nil), do: DateTime.utc_now()
  defp parse_timestamp(ts) when is_integer(ts), do: DateTime.from_unix!(ts)
  defp parse_timestamp(ts) when is_binary(ts), do: DateTime.from_iso8601(ts) |> elem(1)
end
