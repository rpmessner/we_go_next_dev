defmodule WeGoNext.Tonight.PullPipeline do
  @moduledoc "Pure, total pull-card lifecycle corresponding to PullPipeline.tla."
  use WeGoNext.StateTable

  @states ~w(waiting in_progress importing projecting building_gold checking ready ready_partial skipped failed stale)a
  @events ~w(encounter_start encounter_end imported_short_reset imported projected built checks_done check_failed step_failed retry rules_changed rebuild done)a
  @guards ~w(always current old_rules can_retry)a
  @effects ~w(progress hide show partial error attempt built invalidate stale)a
  @transitions [
    {:waiting, :encounter_start, :always, :in_progress, [:progress]},
    {:in_progress, :encounter_end, :always, :importing, []},
    {:importing, :imported_short_reset, :always, :skipped, [:hide]},
    {:importing, :imported, :always, :projecting, []},
    {:projecting, :projected, :always, :building_gold, []},
    {:building_gold, :built, :always, :checking, [:built]},
    {:checking, :checks_done, :current, :ready, [:show]},
    {:checking, :check_failed, :current, :ready_partial, [:partial]},
    {:checking, :checks_done, :old_rules, :stale, [:stale]},
    {:checking, :check_failed, :old_rules, :stale, [:stale]},
    {:importing, :step_failed, :always, :failed, [:error, :attempt]},
    {:projecting, :step_failed, :always, :failed, [:error, :attempt]},
    {:building_gold, :step_failed, :always, :failed, [:error, :attempt]},
    {:failed, :retry, :can_retry, :importing, []},
    {:ready, :rules_changed, :always, :stale, [:invalidate, :stale]},
    {:ready_partial, :rules_changed, :always, :stale, [:invalidate, :stale]},
    {:stale, :rebuild, :always, :projecting, []}
  ]
  @rows @transitions ++
          (for state <- @states,
               event <- @events,
               not Enum.any?(@transitions, fn {s, e, g, _, _} ->
                 s == state and e == event and g == :always
               end) do
             effects = if event == :rules_changed, do: [:invalidate], else: []
             {state, event, :always, state, effects}
           end)

  def initial, do: %{card: :none, attempts: 0, max_attempts: 2, rules: 0, built_with: 0}

  def step(state, event, ctx),
    do: WeGoNext.StateTable.step(@rows, state, event, ctx, &guard/2, &reduce/2)

  defp guard(:always, _), do: true
  defp guard(:current, ctx), do: ctx.built_with == ctx.rules
  defp guard(:old_rules, ctx), do: ctx.built_with != ctx.rules
  defp guard(:can_retry, ctx), do: ctx.attempts < ctx.max_attempts

  defp reduce(:progress, ctx), do: %{ctx | card: :in_progress}
  defp reduce(:hide, ctx), do: %{ctx | card: :none}
  defp reduce(:show, ctx), do: %{ctx | card: :shown}
  defp reduce(:partial, ctx), do: %{ctx | card: :shown_partial}
  defp reduce(:error, ctx), do: %{ctx | card: :error}
  defp reduce(:stale, ctx), do: %{ctx | card: :stale}
  defp reduce(:attempt, ctx), do: %{ctx | attempts: ctx.attempts + 1}
  defp reduce(:built, ctx), do: %{ctx | built_with: ctx.rules}
  defp reduce(:invalidate, ctx), do: %{ctx | rules: ctx.rules + 1}
end
