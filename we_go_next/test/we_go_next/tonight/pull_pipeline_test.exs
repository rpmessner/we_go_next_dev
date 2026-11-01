defmodule WeGoNext.Tonight.PullPipelineTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Tonight.PullPipeline, as: M

  test "four model rules hold after every prefix of random event sequences" do
    :rand.seed(:exsss, {12, 45, 19})

    for _ <- 1..300 do
      Enum.reduce(1..200, {:waiting, M.initial()}, fn _, {state, ctx} ->
        event = Enum.random(M.events())
        {:ok, next, ctx, _} = M.step(state, event, ctx)
        if ctx.card in [:shown, :shown_partial], do: assert(ctx.built_with == ctx.rules)
        if next == :skipped, do: assert(ctx.card == :none)
        if next == :failed, do: assert(ctx.card == :error)
        assert ctx.attempts <= ctx.max_attempts
        {next, ctx}
      end)
    end
  end

  test "generated matrix and diagram match the implementation" do
    root = Path.expand("../../../../docs/ai-analysis/statecharts/pull-pipeline", __DIR__)
    assert File.read!(Path.join(root, "implementation-matrix.md")) == M.matrix()
    assert File.read!(Path.join(root, "implementation.mmd")) == M.diagram()
  end

  test "checks finishing after a rules change are stale, never ready" do
    ctx = %{card: :none, attempts: 0, max_attempts: 3, rules: 0, built_with: 0}

    {state, ctx} =
      Enum.reduce(
        [
          :encounter_start,
          :encounter_end,
          :imported,
          :projected,
          :built,
          :rules_changed,
          :checks_done
        ],
        {:waiting, ctx},
        fn event, {state, ctx} ->
          {:ok, next, ctx, _} = M.step(state, event, ctx)
          {next, ctx}
        end
      )

    assert state == :stale
    assert ctx.card == :stale
  end
end
