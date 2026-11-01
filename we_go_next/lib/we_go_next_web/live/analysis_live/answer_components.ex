defmodule WeGoNextWeb.AnalysisLive.AnswerComponents do
  @moduledoc "Answer review surfaces over recorded Tool results."
  use WeGoNextWeb, :html
  alias WeGoNext.Analysis.AnswerReview
  alias WeGoNextWeb.AnalysisLive.ToolAnswer

  attr(:page, :map, required: true)
  attr(:review, :map, required: true)
  attr(:page_state, :atom, required: true)
  attr(:verdict_message, :string, default: nil)
  attr(:log, :map, required: true)

  def answer_details(assigns) do
    assigns = assign(assigns, :tool_result, ToolAnswer.decode(assigns.page))

    ~H"""
    <div role="tablist" aria-label="Answer details" class="mt-5 flex flex-wrap gap-1 border-b border-zinc-700 pb-2">
      <button :for={{tab, label} <- [{"answer", "Answer"}, {"evidence", "Evidence"}, {"checked", "What it checked"}, {"verdict", "Verdict"}]}
        id={"tab-#{tab}"} type="button" role="tab" aria-selected={to_string(@page.tab == tab)} aria-controls={"analysis-#{tab}"}
        phx-click="answer_tab" phx-value-tab={tab}
        class={["rounded-md px-3 py-2 text-sm hover:bg-zinc-700", if(@page.tab == tab, do: "bg-zinc-700 text-zinc-100", else: "text-zinc-400")]}>{label}</button>
    </div>
    <ToolAnswer.answer :if={@page.tab == "answer" && @tool_result} result={@tool_result} />
    <article :if={@page.tab == "answer" && is_nil(@tool_result)} id="analysis-answer" role="tabpanel" aria-label="Answer" class="mt-6 whitespace-pre-wrap break-words text-sm leading-7 text-zinc-200"><span :for={part <- AnswerReview.parts(@page.text)}><button :if={AnswerReview.citation?(part) && AnswerReview.citation_index(part, @review.evidence) != nil} type="button" phx-click="inspect_evidence" phx-value-citation={part} class="text-left text-blue-400 underline decoration-blue-400/40 underline-offset-4">{part}</button><span :if={!AnswerReview.citation?(part) || AnswerReview.citation_index(part, @review.evidence) == nil}>{part}</span></span></article>
    <section :if={@page.tab == "evidence"} id="analysis-evidence" role="tabpanel" class="mt-5 space-y-3">
      <p class="text-sm text-zinc-400">Recorded Tool rows, not a new query. Missing evidence is not proof that a claim is correct.</p>
      <p :if={@review.evidence == []} class="text-sm text-zinc-400">No evidence rows recorded for this answer.</p>
      <div :for={{entry, index} <- Enum.with_index(@review.evidence)} class="min-w-0 rounded-lg border border-zinc-700 p-3">
        <button id={"evidence-#{index}"} type="button" phx-click="inspect_evidence" phx-value-index={index} class="text-left text-sm text-blue-400">{entry.tool} · row {index + 1} · Inspect evidence</button>
        <.recap_link entry={entry} question={@page.question} log={@log} />
      </div>
    </section>
    <section :if={@page.tab == "checked"} id="analysis-checked" role="tabpanel" class="mt-5 space-y-3">
      <p class="text-sm text-zinc-400">Only these recorded checks support the answer. Unlisted Tools and scopes were not checked.</p>
      <p :if={@review.groups == []} class="text-sm text-zinc-400">No Tool calls recorded.</p>
      <div :for={group <- @review.groups} class="min-w-0 rounded-lg border border-zinc-700 p-3">
        <h3 class="text-sm font-medium">{group.tool} · {length(group.pages)} {if length(group.pages) == 1, do: "page", else: "pages"}</h3>
        <pre class="mt-2 whitespace-pre-wrap break-all text-xs text-zinc-400">{AnswerReview.json(group.scope)}</pre>
        <details class="mt-3 text-sm text-zinc-300"><summary class="cursor-pointer">Raw calls</summary><pre :for={call <- group.pages} class="mt-3 max-h-80 overflow-auto whitespace-pre-wrap break-all text-xs">{AnswerReview.json(%{args: call.args, result: call.result, error: call.error})}</pre></details>
      </div>
    </section>
    <section :if={@page.tab == "verdict"} id="analysis-verdict" role="tabpanel" class="mt-5">
      <form :if={@page_state == :answered} id="answer-verdict" phx-submit="record_verdict" class="space-y-3">
        <label for="verdict-correction" class="block text-sm text-zinc-300">Your correction or context</label>
        <textarea id="verdict-correction" name="verdict[correction]" rows="3" maxlength="3000" class="w-full rounded-lg border-zinc-600 bg-zinc-900 text-sm"></textarea>
        <div class="flex flex-wrap gap-2"><button :for={{value, label} <- [{"correct", "Correct"}, {"partly", "Partly"}, {"wrong", "Wrong"}]} type="submit" name="verdict[value]" value={value} class="rounded-lg border border-zinc-600 px-4 py-2 text-sm hover:bg-zinc-700">{label}</button></div>
      </form>
      <p :if={@page_state != :answered} class="text-sm text-zinc-400">Review the answer when it has finished.</p>
      <p :if={@verdict_message} role="status" class="mt-3 text-sm text-zinc-300">{@verdict_message}</p>
      <div :for={verdict <- @review.verdicts} class="mt-4 break-words border-t border-zinc-700 pt-3 text-sm"><strong>{verdict.verdict}</strong><p class="mt-1 whitespace-pre-wrap text-zinc-400">{verdict.correction}</p></div>
    </section>
    <aside :if={@page.inspector} id="evidence-inspector" aria-label="Evidence inspector" class="mt-5 min-w-0 rounded-lg border border-blue-800 bg-zinc-900 p-4 lg:fixed lg:inset-y-6 lg:right-6 lg:z-30 lg:w-96 lg:overflow-auto lg:shadow-2xl">
      <div class="flex items-center justify-between gap-3"><h3 class="font-medium">Recorded evidence · {@page.inspector.tool}</h3><button id="close-inspector" type="button" phx-click="close_inspector" class="text-sm text-blue-400">Close</button></div>
      <pre class="mt-4 max-h-96 overflow-auto whitespace-pre-wrap break-all text-xs leading-5">{AnswerReview.json(%{row: @page.inspector.row, provenance: @page.inspector.source})}</pre>
      <.recap_link entry={@page.inspector} question={@page.question} log={@log} />
      <.recap_link :for={entry <- @page.inspector[:recap_entries] || []} entry={entry} question={@page.question} log={@log} />
    </aside>
    """
  end

  attr(:entry, :map, required: true)
  attr(:question, :map, required: true)
  attr(:log, :map, required: true)

  defp recap_link(assigns) do
    ~H"""
    <.link :if={@entry.recap} navigate={(~p"/encounters/#{@entry.recap.key}?#{%{tab: "deaths", answer: @question.id, log: @log.id}}") <> "##{@entry.recap.death}"} class="mt-2 block break-words text-sm text-blue-400">Open Death Recap · {@entry.row["player_name"] || @entry.row["target_guid"]} · {@entry.row["died_at_ms_into_fight"]} ms →</.link>
    """
  end
end
