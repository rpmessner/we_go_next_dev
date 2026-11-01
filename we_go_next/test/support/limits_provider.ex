defmodule WeGoNext.Support.LimitsProvider do
  @moduledoc false
  @behaviour WeGoNext.Analysis.Provider

  def request(_system, _messages, _model, notify, opts) do
    notify.({:text_delta, "Partial finding [inference]."})
    notify.({:usage, %{"input_tokens" => 10}})
    if owner = opts[:test_owner], do: send(owner, {:limits_request, self()})

    receive do
      :finish ->
        {:ok,
         %{
           "content" => [%{"type" => "text", "text" => "Completed finding [inference]."}],
           "usage" => %{"input_tokens" => 10, "output_tokens" => 10},
           "stop_reason" => "end_turn"
         }}

      :fail ->
        {:error, "Stubbed API error"}
    end
  end
end
