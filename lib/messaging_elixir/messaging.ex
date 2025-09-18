defmodule MessagingElixir.Messaging do
  @moduledoc """
  Core messaging domain logic: sending, receiving, and listing
  conversations/messages across providers.
  """

  import Ecto.Query, warn: false
  require Ecto.Query

  alias Ecto.Changeset
  alias MessagingElixir.Repo
  alias MessagingElixir.Messaging.{Conversation, Message}

  @default_conversation_per_page 20
  @max_conversation_per_page 100
  @default_message_per_page 50
  @max_message_per_page 200
  @sms_types ~w(sms mms)

  @type pagination_meta :: %{
          total_count: non_neg_integer(),
          total_pages: non_neg_integer(),
          page: pos_integer(),
          per_page: pos_integer()
        }

  @doc """
  Queues an outbound SMS or MMS to be sent via the SMS provider.

  Returns `{:ok, %Message{}}` or `{:error, %Changeset{}}`.
  """
  def send_sms(params) do
    with {:ok, attrs} <- validate_outbound_sms(params),
         {:ok, conversation} <- upsert_conversation(attrs.participants, attrs.event_at),
         {:ok, message} <- persist_message(conversation, outbound_message_attrs(attrs)) do
      queue_delivery(message)
      {:ok, message}
    end
  end

  @doc """
  Queues an outbound email message.
  """
  def send_email(params) do
    with {:ok, attrs} <- validate_outbound_email(params),
         {:ok, conversation} <- upsert_conversation(attrs.participants, attrs.event_at),
         {:ok, message} <- persist_message(conversation, outbound_message_attrs(attrs)) do
      queue_delivery(message)
      {:ok, message}
    end
  end

  @doc """
  Persists an inbound SMS or MMS webhook payload.
  """
  def receive_sms_webhook(params) do
    with {:ok, attrs} <- validate_inbound_sms(params),
         {:ok, conversation} <- upsert_conversation(attrs.participants, attrs.event_at),
         {:ok, message} <- persist_message(conversation, inbound_message_attrs(attrs)) do
      {:ok, message}
    end
  end

  @doc """
  Persists an inbound email webhook payload.
  """
  def receive_email_webhook(params) do
    with {:ok, attrs} <- validate_inbound_email(params),
         {:ok, conversation} <- upsert_conversation(attrs.participants, attrs.event_at),
         {:ok, message} <- persist_message(conversation, inbound_message_attrs(attrs)) do
      {:ok, message}
    end
  end

  @doc """
  Returns paginated conversations ordered by most recent activity.
  """
  def list_conversations(opts \\ %{}) do
    %{page: page, per_page: per_page} =
      pagination_config(opts, @default_conversation_per_page, @max_conversation_per_page)

    query =
      from c in Conversation,
        order_by: [desc: c.last_message_at]

    paginate(query, page, per_page)
  end

  @doc """
  Returns paginated messages for the given conversation ordered chronologically.
  """
  def list_messages(conversation_id, opts \\ %{}) do
    %{page: page, per_page: per_page} =
      pagination_config(opts, @default_message_per_page, @max_message_per_page)

    query =
      from m in Message,
        where: m.conversation_id == ^conversation_id,
        order_by: [asc: coalesce(m.sent_at, m.inserted_at), asc: m.inserted_at]

    paginate(query, page, per_page)
  end

  @doc """
  Fetches a conversation by id, raising if it does not exist.
  """
  def get_conversation!(id), do: Repo.get!(Conversation, id)

  def get_message!(id), do: Repo.get!(Message, id)

  ## Validation helpers

  defp validate_outbound_sms(params) do
    types = %{
      from: :string,
      to: :string,
      type: :string,
      body: :string,
      attachments: {:array, :string},
      timestamp: :string
    }

    {%{}, types}
    |> Changeset.cast(params, Map.keys(types))
    |> Changeset.validate_required([:from, :to, :type, :body])
    |> Changeset.update_change(:type, &normalize_kind/1)
    |> Changeset.validate_inclusion(:type, @sms_types)
    |> sanitize_attachments()
    |> ensure_timestamp(:timestamp, default: fn -> DateTime.utc_now() end)
    |> Changeset.apply_action(:insert)
    |> case do
      {:ok, attrs} ->
        {:ok,
         %{
           kind: attrs.type,
           direction: "outbound",
           status: "queued",
           provider_message_id: nil,
           from: normalize_address(attrs.from),
           to: normalize_address(attrs.to),
           body: attrs.body,
           attachments: attrs.attachments || [],
           metadata: %{source: "api"},
           event_at: attrs.timestamp,
           participants: conversation_participants(attrs.from, attrs.to)
         }}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  defp validate_outbound_email(params) do
    types = %{
      from: :string,
      to: :string,
      body: :string,
      attachments: {:array, :string},
      timestamp: :string
    }

    {%{}, types}
    |> Changeset.cast(params, Map.keys(types))
    |> Changeset.validate_required([:from, :to, :body])
    |> sanitize_attachments()
    |> ensure_timestamp(:timestamp, default: fn -> DateTime.utc_now() end)
    |> Changeset.apply_action(:insert)
    |> case do
      {:ok, attrs} ->
        {:ok,
         %{
           kind: "email",
           direction: "outbound",
           status: "queued",
           provider_message_id: nil,
           from: normalize_address(attrs.from),
           to: normalize_address(attrs.to),
           body: attrs.body,
           attachments: attrs.attachments || [],
           metadata: %{source: "api"},
           event_at: attrs.timestamp,
           participants: conversation_participants(attrs.from, attrs.to)
         }}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  defp validate_inbound_sms(params) do
    types = %{
      from: :string,
      to: :string,
      type: :string,
      messaging_provider_id: :string,
      body: :string,
      attachments: {:array, :string},
      timestamp: :string
    }

    {%{}, types}
    |> Changeset.cast(params, Map.keys(types))
    |> Changeset.validate_required([:from, :to, :type, :messaging_provider_id, :timestamp])
    |> Changeset.update_change(:type, &normalize_kind/1)
    |> Changeset.validate_inclusion(:type, @sms_types)
    |> sanitize_attachments()
    |> ensure_timestamp(:timestamp, required: true)
    |> Changeset.apply_action(:insert)
    |> case do
      {:ok, attrs} ->
        {:ok,
         %{
           kind: attrs.type,
           direction: "inbound",
           status: "received",
           provider_message_id: attrs.messaging_provider_id,
           from: normalize_address(attrs.from),
           to: normalize_address(attrs.to),
           body: attrs.body,
           attachments: attrs.attachments || [],
           metadata: %{provider: "sms"},
           event_at: attrs.timestamp,
           participants: conversation_participants(attrs.from, attrs.to)
         }}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  defp validate_inbound_email(params) do
    types = %{
      from: :string,
      to: :string,
      xillio_id: :string,
      body: :string,
      attachments: {:array, :string},
      timestamp: :string
    }

    {%{}, types}
    |> Changeset.cast(params, Map.keys(types))
    |> Changeset.validate_required([:from, :to, :xillio_id, :body, :timestamp])
    |> sanitize_attachments()
    |> ensure_timestamp(:timestamp, required: true)
    |> Changeset.apply_action(:insert)
    |> case do
      {:ok, attrs} ->
        {:ok,
         %{
           kind: "email",
           direction: "inbound",
           status: "received",
           provider_message_id: attrs.xillio_id,
           from: normalize_address(attrs.from),
           to: normalize_address(attrs.to),
           body: attrs.body,
           attachments: attrs.attachments || [],
           metadata: %{provider: "email"},
           event_at: attrs.timestamp,
           participants: conversation_participants(attrs.from, attrs.to)
         }}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  ## Persistence helpers

  defp outbound_message_attrs(attrs) do
    Map.merge(attrs, %{sent_at: nil})
  end

  defp inbound_message_attrs(attrs) do
    Map.merge(attrs, %{sent_at: attrs.event_at})
  end

  defp persist_message(%Conversation{} = conversation, attrs) do
    attrs = Map.put(attrs, :conversation_id, conversation.id)

    %Message{}
    |> Message.changeset(attrs)
    |> Repo.insert()
  end

  defp upsert_conversation(participants, event_at) do
    conversation_key = conversation_key(participants)

    Repo.transaction(fn ->
      case Repo.get_by(Conversation, [conversation_key: conversation_key], lock: "FOR UPDATE") do
        nil ->
          %Conversation{}
          |> Conversation.changeset(%{
            conversation_key: conversation_key,
            participants: participants,
            last_message_at: event_at
          })
          |> Repo.insert()
          |> case do
            {:ok, conversation} -> conversation
            {:error, changeset} -> Repo.rollback(changeset)
          end

        conversation ->
          case maybe_update_conversation(conversation, participants, event_at) do
            {:ok, conversation} -> conversation
            {:error, changeset} -> Repo.rollback(changeset)
          end
      end
    end)
    |> case do
      {:ok, conversation} -> {:ok, conversation}
      {:error, changeset} -> {:error, changeset}
    end
  end

  defp maybe_update_conversation(conversation, participants, event_at) do
    merged_participants =
      (conversation.participants ++ participants)
      |> Enum.filter(& &1)
      |> Enum.uniq()
      |> Enum.sort()

    new_last_message_at = max_datetime(conversation.last_message_at, event_at)

    updates = %{}

    updates =
      if merged_participants != conversation.participants do
        Map.put(updates, :participants, merged_participants)
      else
        updates
      end

    updates =
      if new_last_message_at != conversation.last_message_at do
        Map.put(updates, :last_message_at, new_last_message_at)
      else
        updates
      end

    if updates == %{} do
      {:ok, conversation}
    else
      conversation
      |> Conversation.changeset(updates)
      |> Repo.update()
    end
  end

  defp max_datetime(nil, candidate), do: candidate
  defp max_datetime(current, nil), do: current

  defp max_datetime(current, candidate) do
    case DateTime.compare(candidate, current) do
      :gt -> candidate
      _ -> current
    end
  end

  defp paginate(query, page, per_page) do
    total_count = Repo.aggregate(query, :count, :id)
    total_pages = total_pages(total_count, per_page)

    entries =
      query
      |> limit(^per_page)
      |> offset(^((page - 1) * per_page))
      |> Repo.all()

    {:ok, entries,
     %{
       total_count: total_count,
       total_pages: total_pages,
       page: page,
       per_page: per_page
     }}
  end

  defp pagination_config(opts, default, max) do
    page =
      opts
      |> fetch_option(:page, 1)
      |> normalize_positive_integer(1)

    per_page =
      opts
      |> fetch_option(:per_page, default)
      |> normalize_positive_integer(default)
      |> min(max)

    %{page: page, per_page: per_page}
  end

  defp fetch_option(opts, key, default) do
    string_key = to_string(key)

    cond do
      Map.has_key?(opts, string_key) -> Map.get(opts, string_key)
      Map.has_key?(opts, key) -> Map.get(opts, key)
      true -> default
    end
  end

  defp total_pages(0, _per_page), do: 0

  defp total_pages(count, per_page) do
    div(count + per_page - 1, per_page)
  end

  ## Normalization helpers

  defp conversation_participants(from, to) do
    [from, to]
    |> Enum.map(&normalize_address/1)
    |> Enum.filter(& &1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp conversation_key(participants) do
    participants
    |> Enum.sort()
    |> Enum.join("|")
  end

  defp normalize_address(nil), do: nil

  defp normalize_address(value) when is_binary(value) do
    value
    |> String.trim()
    |> normalize_email_case()
  end

  defp normalize_email_case(value) do
    if String.contains?(value, "@"), do: String.downcase(value), else: value
  end

  defp normalize_kind(nil), do: nil
  defp normalize_kind(value) when is_binary(value), do: String.downcase(String.trim(value))

  defp sanitize_attachments(changeset) do
    case Changeset.get_change(changeset, :attachments) do
      nil -> Changeset.put_change(changeset, :attachments, [])
      list when is_list(list) -> changeset
      _ -> Changeset.add_error(changeset, :attachments, "must be an array of strings")
    end
  end

  defp ensure_timestamp(changeset, field, opts) do
    required? = Keyword.get(opts, :required, false)
    default_fun = Keyword.get(opts, :default, fn -> nil end)

    case Changeset.get_change(changeset, field) do
      nil ->
        if required? do
          Changeset.add_error(changeset, field, "can't be blank")
        else
          case default_fun.() do
            nil -> changeset
            value -> Changeset.put_change(changeset, field, value)
          end
        end

      %DateTime{} = datetime ->
        Changeset.put_change(changeset, field, datetime)

      %NaiveDateTime{} = datetime ->
        datetime
        |> DateTime.from_naive!("Etc/UTC")
        |> then(&Changeset.put_change(changeset, field, &1))

      value when is_binary(value) ->
        case DateTime.from_iso8601(value) do
          {:ok, datetime, _offset} ->
            Changeset.put_change(changeset, field, datetime)

          {:error, _reason} ->
            Changeset.add_error(changeset, field, "must be an ISO8601 timestamp")
        end

      _ ->
        Changeset.add_error(changeset, field, "must be an ISO8601 timestamp")
    end
  end

  defp normalize_positive_integer(value, _default) when is_integer(value) and value > 0, do: value
  defp normalize_positive_integer(value, default) when is_integer(value), do: default

  defp normalize_positive_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} when int > 0 -> int
      _ -> default
    end
  end

  defp normalize_positive_integer(_value, default), do: default

  defp queue_delivery(%Message{} = message) do
    MessagingElixir.Messaging.Dispatcher.queue(message)
  end
end
