defmodule MessagingElixirWeb.FallbackController do
  use MessagingElixirWeb, :controller

  alias MessagingElixirWeb.ChangesetJSON

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(ChangesetJSON.errors(changeset))
  end

  def call(conn, {:error, :not_found}) do
    send_resp(conn, :not_found, "")
  end
end
