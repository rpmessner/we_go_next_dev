defmodule WeGoNextWeb.AnalysisPageStateTest do
  use ExUnit.Case, async: true
  alias WeGoNextWeb.AnalysisLive.PageState

  test "the total table matches its reviewed matrix and diagram" do
    root = Path.expand("../../../../docs/state-machines/analysis-page", __DIR__)
    assert File.read!(Path.join(root, "implementation-matrix.md")) == PageState.matrix()
    assert File.read!(Path.join(root, "implementation.mmd")) == PageState.diagram()
    assert PageState.step(:empty, :unknown, PageState.initial()) == :invalid

    reachable =
      Enum.reduce(1..length(PageState.states()), MapSet.new([:no_log]), fn _, known ->
        Enum.reduce(PageState.rows(), known, fn {from, _, _, to, _}, acc ->
          if MapSet.member?(known, from), do: MapSet.put(acc, to), else: acc
        end)
      end)

    assert reachable == MapSet.new(PageState.states())
  end

  test "review surfaces are scoped to the selected answer and reset when selection changes" do
    question = %{id: "one", state: "answered", answer: "First answer"}

    {:ok, state, ctx, _} =
      PageState.step(:no_log, :snapshot, %{
        PageState.initial()
        | input: %{log: :log, question: question}
      })

    Enum.each(~w(answer evidence checked verdict), fn tab ->
      {:ok, ^state, data, _} = PageState.step(state, :tab, %{ctx | input: tab})
      assert data.tab == tab
    end)

    {:ok, ^state, ctx, _} = PageState.step(state, :inspect, %{ctx | input: %{row: "raw"}})
    assert ctx.inspector == %{row: "raw"}

    for log <- [nil, :log], selected <- [nil, %{question | id: "two"}] do
      {:ok, _, data, _} =
        PageState.step(state, :snapshot, %{ctx | input: %{log: log, question: selected}})

      assert data.inspector == nil
      assert data.tab == "answer"
    end

    for state <- PageState.states(), event <- [:tab, :inspect] do
      {:ok, _, data, []} =
        PageState.step(state, event, %{PageState.initial() | input: "evidence"})

      assert data.inspector == nil
      assert data.tab == "answer"
    end
  end

  test "random navigation preserves picker return positions, scopes, and follow-up parents" do
    :rand.seed(:exsss, {8, 125, 519})

    questions =
      for id <- ~w(one two),
          scope <- ~w(night pull mechanic),
          do: %{
            id: id,
            state: "answered",
            answer: "Answer #{id}",
            scope: %{"log" => 1, "scope" => scope}
          }

    Enum.reduce(1..5000, {:no_log, PageState.initial()}, fn _, {state, ctx} ->
      event =
        Enum.random([
          :snapshot,
          :open_picker,
          :cancel_picker,
          :follow_up,
          :choose_question,
          :tab,
          :inspect,
          :close_inspector
        ])

      input =
        case event do
          :snapshot ->
            %{
              log: Enum.random([nil, :log]),
              question: Enum.random([nil | questions]),
              scope: Enum.random(~w(night pull mechanic))
            }

          :choose_question ->
            Enum.random(~w(free_text padding wipe_cause invalid))

          :tab ->
            Enum.random(~w(answer evidence checked verdict invalid))

          _ ->
            %{row: "raw evidence"}
        end

      {:ok, next, data, _} = PageState.step(state, event, %{ctx | input: input})
      assert not data.picker or (data.log != nil and data.picker_return != nil)

      if data.picker do
        assert data.scope == ctx.scope or event == :snapshot
      end

      if data.parent, do: assert(data.parent == data.question.id)

      if event == :cancel_picker and ctx.picker do
        assert Map.take(data, [:tab, :inspector, :parent, :choice]) == ctx.picker_return
        assert data.question == ctx.question
        assert data.scope == ctx.scope
      end

      if data.question && data.log, do: assert(data.question.scope["log"] == 1)
      {next, data}
    end)
  end

  test "background snapshots preserve an open picker and chosen question on the same selection" do
    question = %{id: "one", state: "thinking", answer: nil}

    {:ok, state, ctx, _} =
      PageState.step(:no_log, :snapshot, %{
        PageState.initial()
        | input: %{log: :log, question: question}
      })

    {:ok, ^state, ctx, _} = PageState.step(state, :open_picker, ctx)

    {:ok, ^state, ctx, _} =
      PageState.step(state, :snapshot, %{ctx | input: %{log: :log, question: question}})

    assert ctx.picker
    {:ok, ^state, ctx, _} = PageState.step(state, :choose_question, %{ctx | input: "padding"})

    {:ok, ^state, ctx, _} =
      PageState.step(state, :snapshot, %{ctx | input: %{log: :log, question: question}})

    assert ctx.choice == "padding"
  end

  test "picker choices are explicit and cannot open without a log" do
    :rand.seed(:exsss, {9, 88, 714})
    events = [:open_picker, :cancel_picker, :choose_question]
    choices = ["free_text", "wipe_cause", "padding", "unknown"]

    Enum.reduce(1..2000, {:no_log, PageState.initial()}, fn _, {state, ctx} ->
      event = Enum.random(events ++ [:snapshot])

      input =
        if event == :snapshot,
          do: %{log: Enum.random([nil, :log]), question: nil},
          else: Enum.random(choices)

      {:ok, next, data, _} = PageState.step(state, event, %{ctx | input: input})
      assert not data.picker or data.log != nil

      assert data.choice == "free_text" or
               WeGoNext.Analysis.BuiltInQuestions.fetch(data.choice) != nil

      if event == :cancel_picker,
        do:
          assert(
            Map.take(data, [:question, :tab, :text, :choice]) ==
              Map.take(ctx, [:question, :tab, :text, :choice])
          )

      {next, data}
    end)
  end

  test "random selection, reload and late deltas never mix answers or resurrect a stopped question" do
    :rand.seed(:exsss, {12, 321, 434})

    questions =
      for id <- ["one", "two"],
          state <- ["thinking", "answered", "failed"],
          do: %{id: id, state: state, answer: if(state == "answered", do: "Answer #{id}")}

    Enum.reduce(1..2000, {:no_log, PageState.initial()}, fn _, {state, ctx} ->
      if :rand.uniform(2) == 1 do
        log = Enum.random([nil, :log])
        question = Enum.random([nil | questions])

        {:ok, next, data, _} =
          PageState.step(state, :snapshot, %{ctx | input: %{log: log, question: question}})

        if is_nil(log) or is_nil(question), do: assert(data.text == "")
        if question && question.answer && log, do: assert(data.text == question.answer)

        if ctx.question && question && ctx.question.id != question.id && is_nil(question.answer),
          do: assert(data.text == "")

        assert next == :no_log == is_nil(log)
        {next, data}
      else
        id = Enum.random(["one", "two"])

        {:ok, next, data, effects} =
          PageState.step(state, :delta, %{ctx | input: {id, "partial "}})

        if ctx.question == nil or ctx.question.id != id or state != :running do
          assert data.text == ctx.text
          assert effects == []
        end

        assert next == state
        {next, data}
      end
    end)
  end
end
