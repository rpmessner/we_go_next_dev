defmodule WeGoNext.Analysis.CodexLifecycleTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Analysis.QuestionLifecycle, as: M

  test "question lease closes before stopping on cancellation and budget crossing" do
    for event <- [:cancel, :budget_exceeded, :timeout, :api_error] do
      ctx = M.initial(regime: :question, token_budget: 100)
      {:ok, :thinking, ctx, _} = M.step(:draft, :ask_agent, ctx)
      assert ctx.lease_open
      {:ok, state, ctx, effects} = M.step(:thinking, event, ctx)
      assert state in [:cancelled, :limit_hit, :failed]
      refute ctx.lease_open

      assert Enum.find_index(effects, &(&1 == :close_lease)) <
               Enum.find_index(effects, &(&1 == :stop_model))
    end
  end

  test "both regimes retain the five properties and question terminal states have no lease" do
    :rand.seed(:exsss, {51, 1, 402})

    for regime <- [:request, :question], kind <- [:agent, :builtin], _ <- 1..200 do
      Enum.reduce(
        1..200,
        {:draft, M.initial(regime: regime, kind: kind, token_budget: 100)},
        fn _, {state, ctx} ->
          {:ok, state, ctx, _} = M.step(state, Enum.random(M.events()), ctx)
          assert kind != :builtin or ctx.model_calls == 0
          assert ctx.turns <= ctx.cap
          assert state not in [:thinking, :calling_tool, :writing] or ctx.timer
          assert ctx.tool_in_flight or ctx.recorded == ctx.tool_calls
          assert not ctx.verdict or state == :judged

          if regime == :question and state not in [:thinking, :calling_tool, :writing],
            do: refute(ctx.lease_open)

          assert ctx == ctx |> Jason.encode!() |> Jason.decode!() |> M.restore()
          {state, ctx}
        end
      )
    end
  end
end
