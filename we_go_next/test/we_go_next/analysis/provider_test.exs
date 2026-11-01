defmodule WeGoNext.Analysis.ProviderTest do
  use ExUnit.Case, async: false
  alias WeGoNext.Analysis.{Anthropic, Provider}

  test "only configured models resolve, with Opus as the default" do
    assert Provider.default_model() == "claude-opus-5-5"
    assert Provider.models() == ["claude-opus-5-5"]
    assert Provider.adapter("claude-opus-5-5") == {:ok, Anthropic}
    assert Provider.adapter("unconfigured-model") == {:error, "Unknown Analysis model"}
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
