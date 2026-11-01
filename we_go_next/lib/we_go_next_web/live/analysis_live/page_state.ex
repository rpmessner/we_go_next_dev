defmodule WeGoNextWeb.AnalysisLive.PageState do
  @moduledoc "Selection and streaming projection, independent of the durable question lifecycle."
  use WeGoNext.StateTable

  @states ~w(no_log empty running answered stopped)a
  @events ~w(snapshot delta tab inspect close_inspector open_picker enter_picker cancel_picker choose_question follow_up)a
  @guards ~w(always no_log empty running answered selected has_question valid_tab can_open_picker picker_open external_picker valid_choice can_follow_up)a
  @effects ~w(restore append set_tab inspect close_inspector open_picker cancel_picker choose_question follow_up set_origin return_to_origin)a
  @rows Enum.flat_map(@states, fn state ->
          [
            {state, :snapshot, :no_log, :no_log, [:restore]},
            {state, :snapshot, :empty, :empty, [:restore]},
            {state, :snapshot, :running, :running, [:restore]},
            {state, :snapshot, :answered, :answered, [:restore]},
            {state, :snapshot, :always, :stopped, [:restore]},
            {state, :delta, :selected, state, [:append]},
            {state, :delta, :always, state, []},
            {state, :tab, :valid_tab, state, [:set_tab]},
            {state, :tab, :always, state, []},
            {state, :inspect, :has_question, state, [:inspect]},
            {state, :inspect, :always, state, []},
            {state, :close_inspector, :always, state, [:close_inspector]},
            {state, :open_picker, :can_open_picker, state, [:open_picker]},
            {state, :open_picker, :always, state, []},
            {state, :enter_picker, :can_open_picker, state, [:set_origin, :open_picker]},
            {state, :enter_picker, :always, state, []},
            {state, :cancel_picker, :external_picker, state, [:cancel_picker, :return_to_origin]},
            {state, :cancel_picker, :picker_open, state, [:cancel_picker]},
            {state, :cancel_picker, :always, state, []},
            {state, :follow_up, :can_follow_up, state, [:open_picker, :follow_up]},
            {state, :follow_up, :always, state, []},
            {state, :choose_question, :valid_choice, state, [:choose_question]},
            {state, :choose_question, :always, state, []}
          ]
        end)

  def initial,
    do: %{
      log: nil,
      question: nil,
      text: "",
      input: nil,
      tab: "answer",
      inspector: nil,
      picker: false,
      choice: "free_text",
      scope: nil,
      parent: nil,
      picker_return: nil,
      origin: nil
    }

  def step(state, event, ctx),
    do: WeGoNext.StateTable.step(@rows, state, event, ctx, &guard/2, &reduce/2)

  defp guard(:always, _), do: true
  defp guard(:can_open_picker, ctx), do: ctx.log != nil and not ctx.picker
  defp guard(:picker_open, ctx), do: ctx.picker
  defp guard(:external_picker, ctx), do: ctx.picker and not is_nil(ctx.origin)

  defp guard(:can_follow_up, ctx),
    do:
      guard(:can_open_picker, ctx) and guard(:has_question, ctx) and
        ctx.question.state in ~w(answered judged)

  defp guard(:valid_choice, ctx),
    do:
      ctx.picker and
        (ctx.input == "free_text" or WeGoNext.Analysis.BuiltInQuestions.fetch(ctx.input) != nil)

  defp guard(:has_question, ctx), do: ctx.log != nil and ctx.question != nil

  defp guard(:valid_tab, ctx),
    do: guard(:has_question, ctx) and ctx.input in ~w(answer evidence checked verdict)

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
    scope = Map.get(ctx.input, :scope)
    same = same_selection?(ctx, log, question, scope)
    review_fields = [:tab, :inspector, :picker, :choice, :parent, :picker_return, :origin]
    review = Map.take(if(same, do: ctx, else: initial()), review_fields)

    ctx
    |> Map.merge(review)
    |> Map.merge(%{
      log: log,
      question: question,
      scope: scope,
      text: restored_text(log, question, same, ctx.text),
      input: nil
    })
  end

  defp reduce(:open_picker, ctx),
    do: %{
      ctx
      | picker: true,
        inspector: nil,
        picker_return: Map.take(ctx, [:tab, :inspector, :parent, :choice]),
        input: nil
    }

  defp reduce(:set_origin, ctx), do: %{ctx | origin: ctx.input}
  defp reduce(:return_to_origin, ctx), do: ctx

  defp reduce(:follow_up, ctx), do: %{ctx | parent: ctx.question.id, choice: "free_text"}

  defp reduce(:cancel_picker, ctx),
    do:
      ctx
      |> Map.merge(ctx.picker_return)
      |> Map.merge(%{picker: false, picker_return: nil, input: nil})

  defp reduce(:choose_question, ctx),
    do: %{ctx | picker: false, choice: ctx.input, picker_return: nil, input: nil}

  defp reduce(:set_tab, ctx), do: %{ctx | tab: ctx.input, inspector: nil, input: nil}
  defp reduce(:inspect, ctx), do: %{ctx | inspector: ctx.input, input: nil}
  defp reduce(:close_inspector, ctx), do: %{ctx | inspector: nil, input: nil}

  defp reduce(:append, ctx) do
    {_id, text} = ctx.input
    %{ctx | text: ctx.text <> text, input: nil}
  end

  defp same_selection?(ctx, log, question, scope),
    do:
      not is_nil(log) and identity(ctx.log) == identity(log) and
        identity(ctx.question) == identity(question) and ctx.scope == scope

  defp identity(%{id: id}), do: id
  defp identity(value), do: value

  defp restored_text(nil, _, _, _), do: ""
  defp restored_text(_, nil, _, _), do: ""
  defp restored_text(_, %{answer: answer}, _, _) when is_binary(answer), do: answer
  defp restored_text(_, _, true, text), do: text
  defp restored_text(_, _, _, _), do: ""
end
