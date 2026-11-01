defmodule WeGoNextWeb.AnalysisLive.DockState do
  @moduledoc "Read-only dock projection. Navigation never starts or restarts a question."
  use WeGoNext.StateTable
  @states ~w(closed empty running answered stopped)a
  @events [:snapshot, :delta]
  @guards ~w(always closed empty running answered selected)a
  @effects [:restore, :append]
  @rows Enum.flat_map(@states, fn state ->
          [
            {state, :snapshot, :closed, :closed, [:restore]},
            {state, :snapshot, :empty, :empty, [:restore]},
            {state, :snapshot, :running, :running, [:restore]},
            {state, :snapshot, :answered, :answered, [:restore]},
            {state, :snapshot, :always, :stopped, [:restore]},
            {state, :delta, :selected, state, [:append]},
            {state, :delta, :always, state, []}
          ]
        end)

  def initial, do: %{question: nil, text: "", input: nil}

  def step(state, event, ctx),
    do: WeGoNext.StateTable.step(@rows, state, event, ctx, &guard/2, &reduce/2)

  defp guard(:always, _), do: true
  defp guard(:closed, ctx), do: not ctx.input.open
  defp guard(:empty, ctx), do: is_nil(ctx.input.question)

  defp guard(:running, ctx),
    do: ctx.input.question.state in ~w(draft computing thinking calling_tool writing)

  defp guard(:answered, ctx), do: ctx.input.question.state in ~w(answered judged)
  defp guard(:selected, %{question: nil}), do: false

  defp guard(:selected, ctx) do
    {id, _} = ctx.input

    ctx.question.id == id and
      ctx.question.state in ~w(draft computing thinking calling_tool writing)
  end

  defp reduce(:restore, ctx) do
    question = if ctx.input.open, do: ctx.input.question

    text =
      cond do
        is_nil(question) -> ""
        is_binary(question.answer) -> question.answer
        ctx.question && ctx.question.id == question.id -> ctx.text
        true -> ""
      end

    %{ctx | question: question, text: text, input: nil}
  end

  defp reduce(:append, ctx), do: %{ctx | text: ctx.text <> elem(ctx.input, 1), input: nil}
end
