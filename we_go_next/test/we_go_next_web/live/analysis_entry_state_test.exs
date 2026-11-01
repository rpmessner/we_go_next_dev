defmodule WeGoNextWeb.AnalysisEntryStateTest do
  use ExUnit.Case, async: true
  alias WeGoNextWeb.AnalysisLive.{DockState, PageState}
  alias WeGoNextWeb.AnalysisEntry

  test "only local known entry pages are return locations" do
    for path <- [
          "/tonight?log=1",
          "/failures?start_date=2026-09-06",
          "/encounters/pull-1?tab=deaths"
        ] do
      assert AnalysisEntry.origin(path) == path
    end

    for path <- [
          nil,
          "https://example.com",
          "//example.com/tonight",
          "/\\example.com",
          "/settings",
          "/encounters/../settings",
          "/tonight#x",
          "/tonight\n"
        ] do
      assert AnalysisEntry.origin(path) == nil
    end
  end

  test "all origin traces cancel to the recorded origin and snapshots preserve it" do
    :rand.seed(:exsss, {7, 8, 9})

    for _ <- 1..200 do
      origin =
        Enum.random([
          "/tonight?log=1",
          "/failures?start_date=2026-09-06",
          "/encounters/pull?tab=damage",
          nil
        ])

      {:ok, :empty, ctx, _} =
        PageState.step(:no_log, :snapshot, %{
          PageState.initial()
          | input: %{log: %{id: 1}, question: nil, scope: "pull:1"}
        })

      {:ok, :empty, ctx, _} = PageState.step(:empty, :enter_picker, %{ctx | input: origin})

      {:ok, :empty, ctx, _} =
        PageState.step(:empty, :snapshot, %{
          ctx
          | input: %{log: %{id: 1}, question: nil, scope: "pull:1"}
        })

      assert ctx.picker
      assert ctx.origin == origin
      {:ok, :empty, ctx, effects} = PageState.step(:empty, :cancel_picker, ctx)
      refute ctx.picker
      assert :return_to_origin in effects == not is_nil(origin)
      assert ctx.origin == origin
      assert ctx.scope == "pull:1"
      assert ctx.question == nil
    end
  end

  test "full Analysis links preserve question identity and log; dock returns retain the tab" do
    for n <- 1..100 do
      q = %{id: "question-#{n}"}
      log = %{id: n}
      uri = AnalysisEntry.destination(nil, log, q) |> URI.parse()
      assert uri.path == "/analysis"
      assert URI.decode_query(uri.query) == %{"log" => to_string(n), "question" => q.id}
      uri = AnalysisEntry.destination("/encounters/pull?tab=deaths", log, q) |> URI.parse()
      assert uri.path == "/encounters/pull"
      assert URI.decode_query(uri.query) == %{"tab" => "deaths", "analysis" => q.id}
    end
  end

  test "dock snapshots and arbitrary deltas never leak another question or revive stopped text" do
    :rand.seed(:exsss, {3, 4, 5})

    Enum.reduce(1..1000, {:closed, DockState.initial()}, fn _, {state, ctx} ->
      question =
        Enum.random([
          nil,
          %{id: 1, state: "writing", answer: nil},
          %{id: 2, state: "answered", answer: "Stored answer"},
          %{id: 3, state: "failed", answer: nil}
        ])

      open = Enum.random([true, false])

      {:ok, state, ctx, _} =
        DockState.step(state, :snapshot, %{ctx | input: %{open: open, question: question}})

      if not open do
        assert state == :closed
        assert ctx.question == nil
        assert ctx.text == ""
      end

      id = Enum.random([1, 2, 3, 4])
      {:ok, state, updated, _} = DockState.step(state, :delta, %{ctx | input: {id, " delta"}})

      if state == :running && ctx.question.id == id do
        assert updated.text == ctx.text <> " delta"
      else
        assert updated.text == ctx.text
      end

      if state == :answered, do: assert(updated.text == "Stored answer")
      {state, updated}
    end)
  end

  test "dock table matches its generated matrix and diagram" do
    root = Path.expand("../../../../docs/state-machines/analysis-entry", __DIR__)
    assert File.read!(Path.join(root, "dock-matrix.md")) == DockState.matrix()
    assert File.read!(Path.join(root, "dock.mmd")) == DockState.diagram()
  end
end
