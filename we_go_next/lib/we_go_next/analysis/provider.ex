defmodule WeGoNext.Analysis.Provider do
  @moduledoc """
  Model boundary for the question lifecycle.

  Adapters return complete, normalized content blocks (`text`, `tool_use`),
  `stop_reason` (`end_turn` or `tool_use`) and a provider usage map. They notify
  with `{:text_delta, text}` and `{:usage, map}` while streaming. A partial or
  failed response must return an error, never an answer. Tool execution belongs
  to QuestionRunner, not the adapter: one Tool per request, none when
  `answer_only: true`. Adapters own provider-specific caching hints and retain
  usage/cache fields without inventing costs. Requests must not retry implicitly.

  The request runs in a supervised task; terminating that task must stop local
  work. This does not promise that a remote provider refunds in-flight tokens.
  """
  alias WeGoNext.Analysis.Anthropic

  @callback request(String.t(), [map()], String.t(), (tuple() -> any()), keyword()) ::
              {:ok, map()} | {:error, String.t()}

  def default_model, do: "claude-opus-5-5"
  def models, do: configured() |> Map.keys() |> Enum.sort()

  def adapter(model) do
    case Map.fetch(configured(), model) do
      {:ok, adapter} -> {:ok, adapter}
      :error -> {:error, "Unknown Analysis model"}
    end
  end

  def request(system, messages, model, notify, opts \\ []) do
    with {:ok, adapter} <- adapter(model) do
      adapter.request(system, messages, model, notify, opts)
    end
  end

  defp configured,
    do: Application.get_env(:we_go_next, :analysis_models, %{default_model() => Anthropic})
end
