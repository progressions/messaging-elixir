ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(MessagingElixir.Repo, :manual)

to_map = fn
  value when is_map(value) -> value
  value when is_list(value) -> Enum.into(value, %{})
  _ -> %{}
end

initial_dispatcher_config =
  Application.get_env(:messaging_elixir, MessagingElixir.Messaging.Dispatcher, [])
  |> to_map.()

initial_mock_delay = Application.get_env(:messaging_elixir, MessagingElixir.Providers.Mock, 50)

test_dispatcher_config =
  initial_dispatcher_config
  |> Map.merge(%{
    providers: %{
      "sms" => MessagingElixir.Providers.TestSuccess,
      "mms" => MessagingElixir.Providers.TestSuccess,
      "email" => MessagingElixir.Providers.TestSuccess
    },
    max_attempts: 1,
    backoff_ms: 0,
    task_supervisor: MessagingElixir.Messaging.TaskSupervisor,
    mode: :sync
  })

Application.put_env(
  :messaging_elixir,
  MessagingElixir.Messaging.Dispatcher,
  test_dispatcher_config
)

Application.put_env(:messaging_elixir, MessagingElixir.Providers.Mock, 0)

ExUnit.after_suite(fn _ ->
  Application.put_env(
    :messaging_elixir,
    MessagingElixir.Messaging.Dispatcher,
    initial_dispatcher_config
  )

  Application.put_env(:messaging_elixir, MessagingElixir.Providers.Mock, initial_mock_delay)
end)
