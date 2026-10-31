defmodule WeGoNext.Analysis.ResultTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Analysis.Result

  test "cap includes evidence and cursors, and continuation loses no rows" do
    rows = for n <- 1..70, do: {%{id: n, value: String.duplicate("界", 70)}, %{pull_id: n}}
    assert {:ok, first} = Result.page(rows, %{}, {"tool", "session"})
    assert first.truncated
    assert byte_size(Jason.encode!(first)) <= 8_192
    all = drain(rows, first, first.data)
    assert Enum.map(all, & &1.id) == Enum.to_list(1..70)

    assert {:error, _} =
             Result.page(rows, %{"cursor" => first.next_cursor}, {"tool", "other-session"})
  end

  test "invalid cursors and single oversized rows are Tool errors" do
    assert {:error, _} = Result.page([], %{"cursor" => "junk"}, "scope")
    assert {:error, _} = Result.page([{String.duplicate("a", 9_000), %{}}], %{}, "scope")
  end

  test "lazy evidence stops at the cap and never prepares rows before the cursor" do
    prepare = fn rows ->
      Stream.map(rows, fn n ->
        send(self(), {:prepared, n})
        {%{id: n, value: String.duplicate("界", 70)}, %{pull_id: n}}
      end)
    end

    rows = Enum.to_list(1..70)
    assert {:ok, first} = Result.page_with(rows, %{}, "lazy", prepare)
    assert first.truncated
    assert byte_size(Jason.encode!(first)) <= Result.cap()
    count = length(first.data)
    for n <- 1..(count + 1), do: assert_receive({:prepared, ^n})
    refute_receive {:prepared, _}

    assert {:ok, next} =
             Result.page_with(rows, %{"cursor" => first.next_cursor}, "lazy", prepare)

    assert hd(next.data).id == count + 1
    for n <- (count + 1)..(count + length(next.data) + 1), do: assert_receive({:prepared, ^n})
    refute_receive {:prepared, _}
    assert Enum.map(drain_lazy(rows, next, first.data ++ next.data, prepare), & &1.id) == rows
    assert {:error, _} = Result.page_with(rows, %{"cursor" => "invalid"}, "lazy", prepare)
  end

  defp drain_lazy(_rows, %{truncated: false}, accumulated, _prepare), do: accumulated

  defp drain_lazy(rows, page, accumulated, prepare) do
    assert {:ok, next} =
             Result.page_with(rows, %{"cursor" => page.next_cursor}, "lazy", prepare)

    assert byte_size(Jason.encode!(next)) <= Result.cap()
    drain_lazy(rows, next, accumulated ++ next.data, prepare)
  end

  defp drain(_rows, %{truncated: false}, accumulated), do: accumulated

  defp drain(rows, page, accumulated) do
    assert {:ok, next} = Result.page(rows, %{"cursor" => page.next_cursor}, {"tool", "session"})
    assert byte_size(Jason.encode!(next)) <= 8_192
    drain(rows, next, accumulated ++ next.data)
  end
end
