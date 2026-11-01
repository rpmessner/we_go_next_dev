defmodule WeGoNext.Analysis.QuestionLifecycleTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Analysis.QuestionLifecycle, as: Machine

  test "draft start failure and recovery are unpaid and agent Retry arms a fresh run" do
    for opts <- [[], [regime: :question, token_budget: 1000]],
        event <- [:start_failed, :recover] do
      ctx = Machine.initial(opts)
      assert {:ok, :failed, failed, effects} = Machine.step(:draft, event, ctx)
      refute :request_model in effects
      refute failed.timer
      assert failed.model_calls == 0
      assert {:ok, :thinking, %{timer: true}, effects} = Machine.step(:failed, :retry, failed)
      assert :request_model in effects
    end
  end

  test "built-in start failures never become paid work on Retry" do
    {:ok, :failed, ctx, []} = Machine.step(:draft, :start_failed, Machine.initial(kind: :builtin))
    assert {:ok, :failed, ^ctx, []} = Machine.step(:failed, :retry, ctx)
  end

  test "AskAgent arms the question timer" do
    assert {:ok, :thinking, %{timer: true}, [:arm_timer, :request_model]} =
             Machine.step(:draft, :ask_agent, Machine.initial())
  end

  test "the five TLA rules hold after every prefix of random event sequences" do
    :rand.seed(:exsss, {731, 192, 519})

    for kind <- [:builtin, :agent], _sequence <- 1..400 do
      Enum.reduce(1..300, {:draft, Machine.initial(kind: kind, cap: 3, raised_cap: 6)}, fn _,
                                                                                           {state,
                                                                                            ctx} ->
        event = Enum.at(Machine.events(), :rand.uniform(length(Machine.events())) - 1)
        {:ok, state, ctx, _} = Machine.step(state, event, ctx)

        if state == :draft do
          assert ctx.model_calls == 0 and ctx.turns == 0 and not ctx.timer and
                   not ctx.tool_in_flight,
                 "DraftIsUnpaid"
        end

        assert kind != :builtin or ctx.model_calls == 0, "BuiltinNeverCallsModel"
        assert ctx.turns <= ctx.cap, "StaysWithinBudget"
        assert state not in [:thinking, :calling_tool, :writing] or ctx.timer, "RunningHasTimer"
        assert ctx.tool_in_flight or ctx.recorded == ctx.tool_calls, "EveryToolCallRecorded"
        assert ctx.tool_calls - ctx.recorded == if(ctx.tool_in_flight, do: 1, else: 0)
        assert not ctx.verdict or state == :judged, "VerdictOnlyOnAnswers"
        {state, ctx}
      end)
    end
  end

  test "recovery never requests paid work and serialized snapshots preserve the rules" do
    :rand.seed(:exsss, {19, 45, 87})

    for _ <- 1..400 do
      {state, ctx} =
        Enum.reduce(1..100, {:draft, Machine.initial(cap: 3, raised_cap: 6)}, fn _,
                                                                                 {state, ctx} ->
          event = Enum.random(Machine.events())
          {:ok, next, ctx, _} = Machine.step(state, event, ctx)
          {next, ctx}
        end)

      assert ctx == ctx |> Jason.encode!() |> Jason.decode!() |> Machine.restore()
      {:ok, next, recovered, effects} = Machine.step(state, :recover, ctx)
      refute :request_model in effects
      refute :start_tool in effects
      refute next == :draft, "NoStrandedDraft"
      assert recovered.model_calls == ctx.model_calls
      assert recovered.turns == ctx.turns

      if state in [:draft, :thinking, :calling_tool, :writing] do
        assert next == :failed
        refute recovered.timer
      end
    end
  end

  test "late Tool returns are recorded after timeout and Continue waits for them" do
    {state, ctx} = run([:ask_agent, :tool_requested, :timeout, :continue])
    assert state == :limit_hit
    refute ctx.raised
    assert ctx.tool_in_flight
    {:ok, :limit_hit, ctx, [:record_tool]} = Machine.step(state, :tool_returned, ctx)
    assert ctx.recorded == 1

    assert {:ok, :thinking, %{raised: true, timer: true}, _} =
             Machine.step(:limit_hit, :continue, ctx)

    for stop <- [:cancel, :timeout] do
      {state, ctx} = run([:ask_agent, :tool_requested, stop, :tool_returned])
      assert state in [:cancelled, :limit_hit]
      assert ctx.recorded == 1
    end
  end

  test "the answer gets the last turn and timeout stops writing; Retry re-arms" do
    {state, ctx} = run([:ask_agent, :tool_requested, :tool_returned])
    assert {:ok, ^state, ^ctx, []} = Machine.step(state, :tool_requested, ctx)
    {:ok, :writing, ctx, _} = Machine.step(state, :answer_started, ctx)
    assert ctx.turns == 2
    assert {:ok, :limit_hit, %{timer: false}, _} = Machine.step(:writing, :timeout, ctx)
    {state, ctx} = run([:ask_agent, :api_error, :timeout, :retry])
    assert state == :thinking
    assert ctx.timer
  end

  test "admitted attempts never exceed the cap, including arbitrary Retry sequences" do
    :rand.seed(:exsss, {71, 2, 91})

    for _ <- 1..400 do
      Enum.reduce(1..300, {:draft, Machine.initial(cap: 3, raised_cap: 6)}, fn _, {state, ctx} ->
        event = Enum.random(Machine.events())
        {:ok, next, after_ctx, effects} = Machine.step(state, event, ctx)
        assert after_ctx.requests <= after_ctx.cap
        if :count_request in effects, do: assert(ctx.requests < ctx.cap)
        if :start_tool in effects, do: assert(ctx.requests < ctx.cap)

        if :raise_cap in effects do
          refute ctx.raised
          refute ctx.tool_in_flight
        end

        {next, after_ctx}
      end)
    end
  end

  test "timer stops every running state and late Tool recording is state independent" do
    for state <- Machine.states() do
      ctx = %{Machine.initial() | timer: true, tool_in_flight: true, tool_calls: 1}
      {:ok, next, timed, effects} = Machine.step(state, :timeout, ctx)

      if state in [:thinking, :calling_tool, :writing] do
        assert next == :limit_hit
        assert :stop_model in effects
        assert timed.limit_reason == "time"
      end

      {:ok, _, recorded, effects} = Machine.step(next, :tool_returned, timed)
      assert :record_tool in effects
      assert recorded.recorded == 1
      refute recorded.tool_in_flight
    end
  end

  test "table artifacts match, every state is reachable, unknown events are invalid" do
    root = Path.expand("../../../../docs/ai-analysis/statecharts/question-lifecycle", __DIR__)
    assert File.read!(Path.join(root, "implementation-matrix.md")) == Machine.matrix()
    assert File.read!(Path.join(root, "implementation.mmd")) == Machine.diagram()

    reachable =
      Enum.reduce(1..10, MapSet.new([:draft]), fn _, known ->
        Enum.reduce(Machine.rows(), known, fn {from, _, _, to, _}, acc ->
          if MapSet.member?(known, from), do: MapSet.put(acc, to), else: acc
        end)
      end)

    assert reachable == MapSet.new(Machine.states())
    assert Machine.step(:draft, :unknown, Machine.initial()) == :invalid
  end

  test "validator rejects a missing pair and unknown effect at compilation" do
    assert_raise ArgumentError, ~r/Unhandled/, fn ->
      Code.compile_string("""
      defmodule MissingPair do
        use WeGoNext.StateTable
        @states [:draft]
        @events [:ask]
        @guards [:always]
        @effects []
        @rows []
      end
      """)
    end

    assert_raise ArgumentError, ~r/Unknown/, fn ->
      WeGoNext.StateTable.validate!([:draft], [:ask], [:always], [], [
        {:draft, :ask, :always, :draft, [:typo]}
      ])
    end
  end

  defp run(events) do
    Enum.reduce(events, {:draft, Machine.initial(cap: 2, raised_cap: 4)}, fn event,
                                                                             {state, ctx} ->
      {:ok, state, ctx, _} = Machine.step(state, event, ctx)
      {state, ctx}
    end)
  end
end
