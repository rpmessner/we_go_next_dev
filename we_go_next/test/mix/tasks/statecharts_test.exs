defmodule Mix.Tasks.StatechartsTest do
  use ExUnit.Case, async: true
  alias Mix.Tasks.Statecharts

  @row {:waiting, :encounter_start, :always, :in_progress, [:progress]}
  @edge {"waiting", "encounter_start", "in_progress"}

  test "phase projection collapses repeated witnesses and ignores totality loops" do
    rows = [@row, {:waiting, :retry, :always, :waiting, []}]
    assert Statecharts.compare([@edge, @edge, {"waiting", "done", "waiting"}], rows) == []
  end

  test "a redirected table row reports both transitions" do
    assert Statecharts.compare([@edge], [put_elem(@row, 3, :failed)]) == [
             model_only: @edge,
             table_only: {"waiting", "encounter_start", "failed"}
           ]
  end

  test "a broken model cannot silently lose an action or gain another" do
    wrong = put_elem(@edge, 1, "encounter_end")
    assert Statecharts.compare([wrong], [@row]) == [model_only: wrong, table_only: @edge]
  end
end
