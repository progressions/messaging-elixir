defmodule MessagingElixirWeb.ChangesetJSON do
  @moduledoc false

  alias Ecto.Changeset

  def errors(%Changeset{} = changeset) do
    %{errors: flatten_errors(changeset)}
  end

  defp flatten_errors(changeset) do
    changeset
    |> Changeset.traverse_errors(&replace_error_message/1)
    |> Enum.flat_map(fn {field, messages} ->
      Enum.map(messages, fn message ->
        %{field: to_string(field), message: message}
      end)
    end)
  end

  defp replace_error_message({message, opts}) do
    Enum.reduce(opts, message, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", to_string(value))
    end)
  end
end
