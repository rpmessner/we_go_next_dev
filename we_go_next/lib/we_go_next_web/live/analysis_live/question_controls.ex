defmodule WeGoNextWeb.AnalysisLive.QuestionControls do
  @moduledoc "Running/stopped controls; the lifecycle remains the authority for actions."
  use WeGoNextWeb, :html
  alias WeGoNext.Analysis.{Budget, QuestionLifecycle}

  def controls(assigns) do
    assigns =
      assigns
      |> assign(:ctx, QuestionLifecycle.restore(assigns.question.lifecycle))
      |> assign(:budget, Budget.for_question(assigns.question))

    ~H"""
    <div id="analysis-budget" class="mt-3 space-y-1 text-xs leading-5 text-zinc-400">
      <p :if={@ctx.kind != :builtin && @ctx.regime == :request}>
        ${Budget.dollars(@budget.session)} / ${Budget.dollars(@ctx.spend_cap_microusd)} session cap
        · {@ctx.requests} / {@ctx.cap} requests · <span class="whitespace-nowrap">10-minute run limit</span>
      </p>
      <p :if={@ctx.kind != :builtin && @ctx.regime == :question}>
        Excluded from the API night cap: subscription cost is unknown, not $0. Whole-question token and 10-minute limits apply.
      </p>
      <p>${Budget.dollars(@budget.night)} API spend / $50.00 night cap<span :if={@budget.excluded > 0}> · {@budget.excluded} subscription {if @budget.excluded == 1, do: "question", else: "questions"} excluded (cost unknown)</span></p>
    </div>
    <div :if={@question.state in ~w(limit_hit failed cancelled)} id="question-stop" role="status" class="mt-4 rounded-lg border border-zinc-600 bg-zinc-900/40 p-4 text-sm leading-6 text-zinc-300">
      <p class="font-medium">{stop_reason(@question, @ctx)}</p>
      <p class="mt-1 text-zinc-400">The partial answer and evidence trail are kept. Nothing resumes automatically.</p>
      <p :if={@ctx.tool_in_flight} class="mt-1 text-zinc-400">Waiting for the running Tool to finish recording before Continue.</p>
      <p :if={@question.state == "limit_hit" && @ctx.raised} class="mt-1 text-zinc-400">The one Continue has been used.</p>
      <p :if={@ctx.limit_reason == "night_spend"} class="mt-1 text-zinc-400">Continue cannot raise the $50 API night cap.</p>
    </div>
    <div :if={allowed?(@question, :cancel, :stop_model) || allowed?(@question, :retry, :request_model) || (@question.state == "limit_hit" && !@ctx.raised && @ctx.limit_reason != "night_spend")} id="question-controls" class="mt-4 flex flex-wrap items-center gap-3">
      <button :if={allowed?(@question, :cancel, :stop_model)} id="cancel-question" type="button" phx-click="question_control" phx-value-action="cancel" phx-disable-with="Cancelling…" class="rounded-lg border border-zinc-600 px-4 py-2 text-sm text-zinc-300 hover:bg-zinc-700 focus-visible:outline focus-visible:outline-2 focus-visible:outline-blue-400">Cancel</button>
      <button :if={allowed?(@question, :retry, :request_model)} id="retry-question" type="button" phx-click="question_control" phx-value-action="retry" phx-disable-with="Retrying…" class="rounded-lg border border-zinc-600 px-4 py-2 text-sm text-blue-400 hover:bg-zinc-700 focus-visible:outline focus-visible:outline-2 focus-visible:outline-blue-400">Retry</button>
      <button :if={@question.state == "limit_hit" && !@ctx.raised && @ctx.limit_reason != "night_spend"} id="continue-question" type="button" phx-click="question_control" phx-value-action="continue" disabled={!allowed?(@question, :continue, :raise_cap)} phx-disable-with="Continuing…" class="rounded-lg border border-zinc-600 px-4 py-2 text-sm text-blue-400 hover:bg-zinc-700 disabled:cursor-not-allowed disabled:opacity-50 focus-visible:outline focus-visible:outline-2 focus-visible:outline-blue-400">Continue once</button>
      <p :if={@question.state == "limit_hit" && !@ctx.raised && @ctx.limit_reason != "night_spend"} class="min-w-0 text-xs leading-5 text-zinc-400">
        {if @ctx.regime == :question, do: "New total cap: #{@ctx.raised_cap} reported tokens", else: "New total caps: $10/session · #{@ctx.raised_cap} requests"} · another 10 minutes. The $50 API night cap stays.
      </p>
      <p :if={@question.state == "failed"} class="text-xs leading-5 text-zinc-400">Retry uses the remaining budget and restarts the 10-minute timer.</p>
    </div>
    """
  end

  defp allowed?(question, event, effect) do
    state = Enum.find(QuestionLifecycle.states(), &(to_string(&1) == question.state))

    case QuestionLifecycle.step(state, event, QuestionLifecycle.restore(question.lifecycle)) do
      {:ok, _, _, effects} -> effect in effects
      _ -> false
    end
  end

  defp stop_reason(%{state: "cancelled"}, _), do: "Cancelled by you."

  defp stop_reason(%{state: "failed"}, %{kind: :builtin}),
    do: "Analysis failed. Run the built-in question again from the picker."

  defp stop_reason(%{state: "failed"}, _),
    do: "Analysis failed. You can Retry explicitly."

  defp stop_reason(_, %{limit_reason: "time"}), do: "Stopped at the 10-minute time limit."
  defp stop_reason(_, %{limit_reason: "requests"}), do: "Stopped at the request limit."

  defp stop_reason(_, %{limit_reason: "session_spend"}),
    do: "Stopped at the API session spend cap."

  defp stop_reason(_, %{limit_reason: "night_spend"}),
    do: "Stopped at the $50 API night spend cap."

  defp stop_reason(_, %{regime: :question}), do: "Stopped at the reported question-token limit."
  defp stop_reason(_, _), do: "Stopped at a question limit."
end
