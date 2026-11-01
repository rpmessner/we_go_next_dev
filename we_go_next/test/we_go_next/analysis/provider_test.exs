defmodule WeGoNext.Analysis.ProviderTest do
  use ExUnit.Case, async: false
  alias WeGoNext.Analysis.{Anthropic, Codex, Provider}

  test "only configured models resolve, with Opus as the default" do
    assert Provider.default_model() == "claude-opus-5-5"
    assert Provider.models() == ["claude-opus-5-5", "gpt-6-astra"]
    assert Provider.adapter("gpt-6-astra") == {:ok, Codex}
    assert Provider.regime("gpt-6-astra") == :question
    assert Provider.regime("claude-opus-5-5") == :request
    assert Provider.adapter("claude-opus-5-5") == {:ok, Anthropic}
    assert Provider.adapter("unconfigured-model") == {:error, "Unknown Analysis model"}
  end

  test "Codex needs an approved token cap; Claude keeps its request options" do
    old = Application.get_env(:we_go_next, :analysis_codex_token_budget)
    Application.delete_env(:we_go_next, :analysis_codex_token_budget)

    on_exit(fn ->
      if old, do: Application.put_env(:we_go_next, :analysis_codex_token_budget, old)
    end)

    assert {:error, _} = Provider.question_options("gpt-6-astra", [])
    assert {:error, _} = Provider.question_options("gpt-6-astra", token_budget: 0)
    assert {:ok, opts} = Provider.question_options("gpt-6-astra", token_budget: 100)
    assert opts[:regime] == :question
    assert opts[:token_budget] == 100
    assert {:ok, opts} = Provider.question_options("claude-opus-5-5", cap: 7)
    assert opts[:regime] == :request
    assert opts[:cap] == 7
  end

  test "model selection follows the configured list, not a guessed name prefix" do
    old = Application.get_env(:we_go_next, :analysis_models)
    Application.put_env(:we_go_next, :analysis_models, %{"operator-choice" => Anthropic})

    on_exit(fn ->
      if old,
        do: Application.put_env(:we_go_next, :analysis_models, old),
        else: Application.delete_env(:we_go_next, :analysis_models)
    end)

    assert Provider.models() == ["operator-choice"]
    assert Provider.adapter("operator-choice") == {:ok, Anthropic}
    assert Provider.adapter("claude-opus-5-5") == {:error, "Unknown Analysis model"}
  end
end
