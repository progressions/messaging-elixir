defmodule MessagingElixir.Messaging.Dispatcher do
  @moduledoc """
  Basic asynchronous dispatcher that simulates provider delivery and updates
  message records. Providers can be swapped via config for testing.
  """

  require Logger

  alias MessagingElixir.Messaging.Message
  alias Ecto.Changeset
  alias MessagingElixir.Repo

  @default_max_attempts 3
  @default_backoff_ms 200

  @doc """
  Enqueues a background task to deliver the given message.
  """
  def queue(%Message{id: message_id}) do
    case dispatch_mode() do
      :sync ->
        deliver_with_retry(message_id, 1)
        :ok

      _ ->
        Task.Supervisor.start_child(supervisor_name(), fn -> deliver_with_retry(message_id, 1) end)

        :ok
    end
  end

  defp dispatch_mode do
    configured(:mode, :async)
  end

  defp deliver_with_retry(message_id, attempt) do
    max_attempts = configured(:max_attempts, @default_max_attempts)

    with %Message{} = message <- Repo.get(Message, message_id),
         provider <- provider_for(message.kind) do
      case provider.send_message(message) do
        {:ok, %{provider_message_id: provider_id, sent_at: sent_at} = info} ->
          mark_sent(message, provider_id, sent_at, info)

        {:error, %{status: status} = _error}
        when status in [429, 500] and attempt < max_attempts ->
          Logger.warning(
            "Retrying delivery for message #{message_id} due to provider status #{status} (attempt #{attempt})"
          )

          backoff(attempt)
          deliver_with_retry(message_id, attempt + 1)

        {:error, error} ->
          Logger.error("Failed to deliver message #{message_id}: #{inspect(error)}")
          mark_failed(message, error)
      end
    else
      nil -> :ok
    end

    :ok
  end

  defp mark_sent(message, provider_id, sent_at, info) do
    metadata = Map.put(message.metadata || %{}, "provider_info", info)

    message
    |> Changeset.change(%{
      status: "sent",
      provider_message_id: provider_id || message.provider_message_id,
      sent_at: sent_at,
      metadata: metadata
    })
    |> Repo.update()

    :ok
  end

  defp mark_failed(message, error) do
    metadata = Map.put(message.metadata || %{}, "provider_error", error)

    message
    |> Changeset.change(%{status: "failed", metadata: metadata})
    |> Repo.update()

    :ok
  end

  defp provider_for(kind) do
    providers = configured(:providers, default_providers())
    Map.get(providers, kind, MessagingElixir.Providers.Mock)
  end

  defp supervisor_name do
    configured(:task_supervisor, MessagingElixir.Messaging.TaskSupervisor)
  end

  defp configured(key, default) do
    Application.get_env(:messaging_elixir, __MODULE__, %{})
    |> normalize_config()
    |> Map.get(key, default)
  end

  defp normalize_config(config) when is_map(config), do: config
  defp normalize_config(config) when is_list(config), do: Map.new(config)
  defp normalize_config(_), do: %{}

  defp default_providers do
    %{
      "sms" => MessagingElixir.Providers.Mock,
      "mms" => MessagingElixir.Providers.Mock,
      "email" => MessagingElixir.Providers.Mock
    }
  end

  defp backoff(attempt) do
    base = configured(:backoff_ms, @default_backoff_ms)
    Process.sleep(base * attempt)
  end
end
