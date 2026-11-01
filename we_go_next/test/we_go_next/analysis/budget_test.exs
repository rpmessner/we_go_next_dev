defmodule WeGoNext.Analysis.BudgetTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Analysis.{Budget, QuestionLifecycle}

  test "standard API usage includes both cache TTLs without double counting cache creation" do
    assert Budget.cost(%{"input_tokens" => 1_000_000}) == 4_000_000
    assert Budget.cost(%{"output_tokens" => 1_000_000}) == 20_000_000
    assert Budget.cost(%{"cache_read_input_tokens" => 1_000_000}) == 200_000
    assert Budget.cost(%{"cache_creation_input_tokens" => 1_000_000}) == 8_000_000

    assert Budget.cost(%{
             "cache_creation_input_tokens" => 1_000_000,
             "cache_creation" => %{
               "ephemeral_1h_input_tokens" => 500_000,
               "ephemeral_5m_input_tokens" => 500_000
             }
           }) == 6_500_000
  end

  test "reported spend is monotonic, and every crossing blocks request admission" do
    :rand.seed(:exsss, {117, 94, 21})
    ctx = QuestionLifecycle.initial()

    for _ <- 1..2000 do
      input = :rand.uniform(2_000_000)
      output = :rand.uniform(300_000)
      before = Budget.cost(%{"input_tokens" => input, "output_tokens" => output})
      after_cost = Budget.cost(%{"input_tokens" => input + 1, "output_tokens" => output + 1})
      assert after_cost == before + 24
      session = :rand.uniform(12_000_000)
      night = :rand.uniform(60_000_000)
      reason = Budget.reason(ctx, session, night)
      assert reason != nil == (session >= 5_000_000 or night >= 50_000_000)
      assert Budget.reason(%{ctx | regime: :question}, session, night) == nil
    end
  end

  test "Continue raises only the session allowance; the night cap is immutable" do
    ctx = QuestionLifecycle.initial()
    assert Budget.reason(ctx, 4_999_999, 49_999_999) == nil
    assert Budget.reason(ctx, 5_000_000, 5_000_000) == "session_spend"
    assert Budget.reason(ctx, 0, 50_000_000) == "night_spend"
    {:ok, :thinking, raised, _} = QuestionLifecycle.step(:limit_hit, :continue, ctx)
    assert Budget.reason(raised, 5_000_000, 5_000_000) == nil
    assert Budget.reason(raised, 10_000_000, 10_000_000) == "session_spend"
    assert Budget.reason(raised, 0, 50_000_000) == "night_spend"
    assert {:ok, :limit_hit, ^raised, []} = QuestionLifecycle.step(:limit_hit, :continue, raised)
  end
end
