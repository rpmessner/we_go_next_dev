defmodule WeGoNext.Analysis.Provider do
  @moduledoc """
  Model boundary for the question lifecycle.

  Adapters return complete, normalized content blocks (`text`, `tool_use`),
  `stop_reason` (`end_turn` or `tool_use`) and a provider usage map. They notify
  with `{:text_delta, text}` and `{:usage, map}` while streaming. A partial or
  failed response must return an error, never an answer. In the `:request`
  regime QuestionRunner executes one Tool per request, none when `answer_only`;
  Anthropic owns its caching hints and never retries implicitly. In `:question`
  mode Codex owns internal requests/Tools and caching, within the runner's wall
  deadline and reported-token budget. Tool admission requires a revocable lease.
  Both retain provider usage fields without inventing costs.

  The request runs in a supervised task; terminating that task must stop local
  work. This does not promise that a remote provider refunds in-flight tokens.
  """
  alias WeGoNext.Analysis.{Anthropic, Codex}

  @callback request(
              String.t(),
              [map()],
              String.t(),
              (tuple() | :budget_exceeded | :wall_timeout -> any()),
              keyword()
            ) ::
              {:ok, map()} | {:error, String.t()}

  def default_model, do: "claude-opus-5-5"
  def models, do: configured() |> Map.keys() |> Enum.sort()

  def adapter(model) do
    case Map.fetch(configured(), model) do
      {:ok, adapter} -> {:ok, adapter}
      :error -> {:error, "Unknown Analysis model"}
    end
  end

  def regime(model) do
    case adapter(model) do
      {:ok, Codex} -> :question
      _ -> :request
    end
  end

  def question_options(model, opts) do
    if regime(model) == :question do
      budget =
        opts[:token_budget] || Application.get_env(:we_go_next, :analysis_codex_token_budget)

      if is_integer(budget) and budget > 0,
        do: {:ok, Keyword.merge(opts, regime: :question, token_budget: budget)},
        else: {:error, "Set an operator-approved ANALYSIS_CODEX_TOKEN_BUDGET before asking Codex"}
    else
      {:ok, Keyword.put(opts, :regime, :request)}
    end
  end

  def request(system, messages, model, notify, opts \\ []) do
    with {:ok, adapter} <- adapter(model) do
      adapter.request(system, messages, model, notify, opts)
    end
  end

  defp configured,
    do:
      Application.get_env(:we_go_next, :analysis_models, %{
        default_model() => Anthropic,
        "gpt-6-astra" => Codex
      })
end
