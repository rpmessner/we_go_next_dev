defmodule WeGoNext.Analysis.QuestionLifecycle do
  @moduledoc "Pure, total question lifecycle. Action names correspond to QuestionLifecycle.tla."
  use WeGoNext.StateTable

  @states ~w(draft computing thinking calling_tool writing answered judged limit_hit failed cancelled)a
  @events ~w(start_failed ask_builtin computed ask_agent tool_requested over_limit tool_returned answer_started answer_done timeout api_error retry cancel continue record_verdict done recover budget_exceeded external_tool_recorded request_started)a
  @guards ~w(always builtin agent tool_budget exhausted answer_budget in_flight timer can_continue question question_agent question_timer question_continue question_answer request request_available)a
  @effects ~w(arm_timer request_model compute charge start_tool record_tool stop_timer stop_model raise_cap verdict finish_answer open_lease close_lease charge_question budget_hit record_external_tool count_request time_limit clear_error)a
  @running ~w(thinking calling_tool writing)a

  @transitions [
    {:draft, :start_failed, :always, :failed, []},
    {:draft, :ask_builtin, :builtin, :computing, [:compute]},
    {:draft, :ask_agent, :agent, :thinking, [:arm_timer, :request_model]},
    {:computing, :computed, :always, :answered, [:finish_answer]},
    {:thinking, :tool_requested, :tool_budget, :calling_tool, [:charge, :start_tool]},
    {:thinking, :over_limit, :exhausted, :limit_hit, [:stop_model]},
    {:thinking, :answer_started, :answer_budget, :writing, [:charge]},
    {:writing, :answer_done, :always, :answered, [:stop_timer, :finish_answer]},
    {:thinking, :api_error, :always, :failed, [:stop_model]},
    {:writing, :api_error, :always, :failed, [:stop_model]},
    {:failed, :retry, :agent, :thinking, [:clear_error, :arm_timer, :request_model]},
    {:failed, :retry, :always, :failed, []},
    {:thinking, :cancel, :always, :cancelled, [:stop_model]},
    {:calling_tool, :cancel, :always, :cancelled, [:stop_model]},
    {:writing, :cancel, :always, :cancelled, [:stop_model]},
    {:limit_hit, :continue, :can_continue, :thinking, [:raise_cap, :arm_timer, :request_model]},
    {:answered, :record_verdict, :always, :judged, [:verdict]},
    {:judged, :record_verdict, :always, :judged, [:verdict]}
  ]

  # Explicit ignored pairs. Guarded transitions have a final ignore row as well.
  # The validator requires every pair, so deleting a row is a compile-time error.
  @ignored %{
    draft:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started answer_done api_error retry cancel continue record_verdict done)a,
    computing:
      ~w(ask_builtin ask_agent tool_requested over_limit answer_started answer_done api_error retry cancel continue record_verdict done)a,
    thinking:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started answer_done retry continue record_verdict done)a,
    calling_tool:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started answer_done api_error retry continue record_verdict done)a,
    writing:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started retry continue record_verdict done)a,
    answered:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started answer_done api_error retry cancel continue done)a,
    judged:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started answer_done api_error retry cancel continue done)a,
    limit_hit:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started answer_done api_error retry cancel continue record_verdict done)a,
    failed:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started answer_done api_error cancel continue record_verdict done)a,
    cancelled:
      ~w(ask_builtin computed ask_agent tool_requested over_limit answer_started answer_done api_error retry cancel continue record_verdict done)a
  }

  @question_rows [
                   {:draft, :ask_agent, :question_agent, :thinking,
                    [:arm_timer, :open_lease, :request_model]},
                   {:failed, :retry, :question_agent, :thinking,
                    [:clear_error, :arm_timer, :open_lease, :request_model]},
                   {:limit_hit, :continue, :question_continue, :thinking,
                    [:raise_cap, :arm_timer, :open_lease, :request_model]},
                   {:thinking, :answer_started, :question_answer, :writing, [:charge_question]},
                   {:writing, :answer_done, :question, :answered,
                    [:close_lease, :stop_timer, :finish_answer]}
                 ] ++
                   Enum.flat_map(@running, fn state ->
                     [
                       {state, :external_tool_recorded, :question, state,
                        [:record_external_tool]},
                       {state, :cancel, :question, :cancelled,
                        [:close_lease, :stop_timer, :stop_model]},
                       {state, :budget_exceeded, :question, :limit_hit,
                        [:budget_hit, :close_lease, :stop_timer, :stop_model]},
                       {state, :timeout, :question_timer, :limit_hit,
                        [:time_limit, :close_lease, :stop_timer, :stop_model]},
                       {state, :api_error, :question, :failed,
                        [:close_lease, :stop_timer, :stop_model]},
                       {state, :recover, :question, :failed,
                        [:close_lease, :stop_timer, :stop_model]}
                     ]
                   end)

  @request_rows [
                  {:thinking, :request_started, :request_available, :thinking, [:count_request]}
                ] ++
                  Enum.map(@running, fn state ->
                    {state, :budget_exceeded, :request, :limit_hit, [:stop_timer, :stop_model]}
                  end)

  @rows @question_rows ++
          @request_rows ++
          @transitions ++
          Enum.flat_map(@states, fn state ->
            returned_to = if state == :calling_tool, do: :thinking, else: state

            returned_effects =
              if state == :calling_tool, do: [:record_tool, :request_model], else: [:record_tool]

            timed_out = if state in @running, do: :limit_hit, else: state

            recovered_to = if state in [:draft | @running], do: :failed, else: state
            recovery_effects = if state in @running, do: [:stop_timer, :stop_model], else: []

            pending_recovery = [:record_tool, :stop_timer, :stop_model]

            [
              {state, :request_started, :always, state, []},
              {state, :budget_exceeded, :always, state, []},
              {state, :external_tool_recorded, :always, state, []},
              {state, :recover, :in_flight, recovered_to, pending_recovery},
              {state, :recover, :always, recovered_to, recovery_effects},
              {state, :tool_returned, :in_flight, returned_to, returned_effects},
              {state, :tool_returned, :always, state, []},
              {state, :timeout, :timer, timed_out, [:time_limit, :stop_timer, :stop_model]},
              {state, :timeout, :always, state, []}
            ] ++
              if(state == :draft, do: [], else: [{state, :start_failed, :always, state, []}]) ++
              Enum.map(Map.fetch!(@ignored, state), &{state, &1, :always, state, []})
          end)

  def initial(opts \\ []) do
    %{
      kind: Keyword.get(opts, :kind, :agent),
      regime: Keyword.get(opts, :regime, :request),
      lease_open: false,
      token_used: 0,
      usage: %{},
      turns: 0,
      requests: 0,
      spend_microusd: if(opts[:regime] == :question, do: nil, else: 0),
      spend_cap_microusd: 5_000_000,
      limit_reason: nil,
      cap:
        if(opts[:regime] == :question,
          do: Keyword.fetch!(opts, :token_budget),
          else: Keyword.get(opts, :cap, 40)
        ),
      raised_cap:
        if(opts[:regime] == :question,
          do: Keyword.fetch!(opts, :token_budget) * 2,
          else: Keyword.get(opts, :raised_cap, 80)
        ),
      raised: false,
      tool_in_flight: false,
      tool_calls: 0,
      recorded: 0,
      timer: false,
      model_calls: 0,
      verdict: false
    }
  end

  def restore(snapshot) do
    Map.new(initial(), fn {key, default} ->
      value = Map.get(snapshot, Atom.to_string(key), default)

      {key, restore_value(key, value)}
    end)
  end

  def step(state, event, ctx),
    do: WeGoNext.StateTable.step(@rows, state, event, ctx, &guard/2, &reduce/2)

  defp restore_value(:regime, value) when value in [:question, "question"], do: :question
  defp restore_value(:regime, _), do: :request
  defp restore_value(:kind, value) when value in [:builtin, "builtin"], do: :builtin
  defp restore_value(:kind, _), do: :agent
  defp restore_value(_, value), do: value

  defp guard(:always, _), do: true
  defp guard(:builtin, ctx), do: ctx.kind == :builtin
  defp guard(:agent, ctx), do: ctx.kind == :agent
  defp guard(:request, ctx), do: ctx.regime == :request
  defp guard(:request_available, ctx), do: ctx.regime == :request and ctx.requests < ctx.cap
  defp guard(:question, ctx), do: ctx.regime == :question
  defp guard(:question_agent, ctx), do: ctx.regime == :question and ctx.kind == :agent
  defp guard(:question_timer, ctx), do: ctx.regime == :question and ctx.timer

  defp guard(:question_continue, ctx),
    do: ctx.regime == :question and not ctx.raised and not ctx.tool_in_flight

  defp guard(:question_answer, ctx), do: ctx.regime == :question and ctx.token_used < ctx.cap

  defp guard(:tool_budget, ctx),
    do: ctx.regime == :request and ctx.turns + 1 < ctx.cap and ctx.requests < ctx.cap

  defp guard(:exhausted, ctx), do: ctx.turns >= ctx.cap
  defp guard(:answer_budget, ctx), do: ctx.regime == :request and ctx.turns < ctx.cap
  defp guard(:in_flight, ctx), do: ctx.tool_in_flight
  defp guard(:timer, ctx), do: ctx.timer

  defp guard(:can_continue, ctx),
    do: not ctx.raised and not ctx.tool_in_flight and ctx.limit_reason != "night_spend"

  defp reduce(:record_external_tool, ctx),
    do: %{ctx | tool_calls: ctx.tool_calls + 1, recorded: ctx.recorded + 1}

  defp reduce(:open_lease, ctx), do: %{ctx | lease_open: true}
  defp reduce(:close_lease, ctx), do: %{ctx | lease_open: false}
  defp reduce(:charge_question, ctx), do: %{ctx | model_calls: ctx.model_calls + 1}

  defp reduce(:budget_hit, ctx),
    do: %{ctx | token_used: max(ctx.token_used, ctx.cap), limit_reason: "tokens"}

  defp reduce(:arm_timer, ctx), do: %{ctx | timer: true}
  defp reduce(:stop_timer, ctx), do: %{ctx | timer: false}
  defp reduce(:charge, ctx), do: %{ctx | turns: ctx.turns + 1, model_calls: ctx.model_calls + 1}
  defp reduce(:start_tool, ctx), do: %{ctx | tool_in_flight: true, tool_calls: ctx.tool_calls + 1}
  defp reduce(:record_tool, ctx), do: %{ctx | tool_in_flight: false, recorded: ctx.recorded + 1}
  defp reduce(:count_request, ctx), do: %{ctx | requests: ctx.requests + 1}
  defp reduce(:time_limit, ctx), do: %{ctx | limit_reason: "time"}

  defp reduce(:raise_cap, ctx),
    do: %{
      ctx
      | raised: true,
        cap: ctx.raised_cap,
        spend_cap_microusd: 10_000_000,
        limit_reason: nil
    }

  defp reduce(:verdict, ctx), do: %{ctx | verdict: true}
  defp reduce(_, ctx), do: ctx
end
