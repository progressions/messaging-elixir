defmodule MessagingElixirWeb.ConversationController do
  use MessagingElixirWeb, :controller

  alias MessagingElixir.Messaging
  alias MessagingElixirWeb.{ConversationJSON, MessageJSON}

  action_fallback MessagingElixirWeb.FallbackController

  def index(conn, params) do
    with {:ok, conversations, meta} <- Messaging.list_conversations(params) do
      conn
      |> put_pagination_headers(meta, fn page ->
        ~p"/api/v1/conversations?page=#{page}&per_page=#{meta.per_page}"
      end)
      |> put_view(ConversationJSON)
      |> render(:index, conversations: conversations)
    end
  end

  def messages(conn, %{"id" => id} = params) do
    conversation = Messaging.get_conversation!(id)

    with {:ok, messages, meta} <- Messaging.list_messages(conversation.id, params) do
      conn
      |> put_pagination_headers(meta, fn page ->
        ~p"/api/v1/conversations/#{conversation.id}/messages?page=#{page}&per_page=#{meta.per_page}"
      end)
      |> put_view(MessageJSON)
      |> render(:list, messages: messages)
    end
  end

  defp put_pagination_headers(conn, meta, link_fun) do
    conn
    |> put_resp_header("x-total-count", Integer.to_string(meta.total_count))
    |> put_resp_header("x-total-pages", Integer.to_string(meta.total_pages))
    |> put_resp_header("x-page", Integer.to_string(meta.page))
    |> put_resp_header("x-per-page", Integer.to_string(meta.per_page))
    |> maybe_put_link_header(meta, link_fun)
  end

  defp maybe_put_link_header(conn, %{total_pages: 0}, _link_fun), do: conn

  defp maybe_put_link_header(conn, meta, link_fun) do
    links =
      []
      |> maybe_add_link(:prev, meta.page > 1, fn -> link_fun.(meta.page - 1) end)
      |> maybe_add_link(:next, meta.page < meta.total_pages, fn -> link_fun.(meta.page + 1) end)
      |> Enum.reverse()

    case links do
      [] -> conn
      _ -> put_resp_header(conn, "link", Enum.join(links, ", "))
    end
  end

  defp maybe_add_link(links, _rel, false, _fun), do: links
  defp maybe_add_link(links, rel, true, fun), do: [link_header(fun.(), rel) | links]

  defp link_header(url, :next), do: "<#{url}>; rel=\"next\""
  defp link_header(url, :prev), do: "<#{url}>; rel=\"prev\""
end
