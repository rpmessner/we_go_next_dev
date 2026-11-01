defmodule WeGoNextWeb.AnalysisLive.PageState do
  @moduledoc "Selection and streaming projection, independent of the durable question lifecycle."
  use WeGoNext.StateTable

  @states ~w(no_log empty running answered stopped)a
  @events ~w(snapshot delta)a
  @guards ~w(always no_log empty running answered selected)a
  @effects ~w(restore append)a
  @rows Enum.flat_map(@states, fn state ->
          [
            {state, :snapshot, :no_log, :no_log, [:restore]},
            {state, :snapshot, :empty, :empty, [:restore]},
            {state, :snapshot, :running, :running, [:restore]},
            {state, :snapshot, :answered, :answered, [:restore]},
            {state, :snapshot, :always, :stopped, [:restore]},
            {state, :delta, :selected, state, [:append]},
            {state, :delta, :always, state, []}
          ]
        end)

  def initial, do: %{log: nil, question: nil, text: "", input: nil}

  def step(state, event, ctx),
    do: WeGoNext.StateTable.step(@rows, state, event, ctx, &guard/2, &reduce/2)

  defp guard(:always, _), do: true
  defp guard(:no_log, ctx), do: is_nil(ctx.input.log)
  defp guard(:empty, ctx), do: is_nil(ctx.input.question)

  defp guard(:running, ctx),
    do: ctx.input.question.state in ~w(draft computing thinking calling_tool writing)

  defp guard(:answered, ctx), do: ctx.input.question.state in ~w(answered judged)

  defp guard(:selected, ctx) do
    {id, _text} = ctx.input

    ctx.log != nil and ctx.question != nil and ctx.question.id == id and
      ctx.question.state in ~w(draft computing thinking calling_tool writing)
  end

  defp reduce(:restore, ctx) do
    %{log: log, question: question} = ctx.input
    same = ctx.question && question && ctx.question.id == question.id
    text = if same, do: ctx.text, else: ""
    text = if question && question.answer, do: question.answer, else: text
    text = if is_nil(log) or is_nil(question), do: "", else: text
    %{ctx | log: log, question: question, text: text, input: nil}
  end

  defp reduce(:append, ctx) do
    {_id, text} = ctx.input
    %{ctx | text: ctx.text <> text, input: nil}
  end
end
