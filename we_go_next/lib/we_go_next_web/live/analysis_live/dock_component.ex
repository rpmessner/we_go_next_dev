defmodule WeGoNextWeb.AnalysisLive.DockComponent do
  @moduledoc "Compact, read-only session placement; review and controls live on the full Analysis page."
  use WeGoNextWeb, :html

  attr(:dock, :map, required: true)
  attr(:state, :atom, required: true)
  attr(:questions, :list, required: true)
  attr(:entry, :map, required: true)
  attr(:path, :any, required: true)
  attr(:picker, :string, required: true)

  def panel(assigns) do
    ~H"""
    <aside id="analysis-dock" aria-label="Pull analysis" data-state={@state} class="order-first min-w-0 rounded-xl border border-zinc-700 bg-zinc-800/50 p-5 xl:sticky xl:top-6 xl:order-last xl:max-h-[85vh] xl:overflow-y-auto">
      <div class="flex flex-wrap items-center justify-between gap-3">
        <h2 class="text-sm font-semibold text-wow-gold">Analysis · this pull</h2>
        <.link id="close-analysis-dock" patch={@path.(nil)} class="text-xs text-zinc-400 hover:text-zinc-200">Close panel</.link>
      </div>
      <p class="mt-2 text-xs leading-5 text-zinc-400">One question at a time. Open the full analysis for evidence, verdicts and running controls.</p>
      <nav :if={@questions != []} aria-label="Saved pull questions" class="mt-4 space-y-2">
        <.link :for={q <- @questions} patch={@path.(q.id)} aria-current={if @dock.question && @dock.question.id == q.id, do: "page"} class={["block break-words rounded-lg border px-3 py-2 text-sm", if(@dock.question && @dock.question.id == q.id, do: "border-blue-700 bg-blue-950/30 text-blue-200", else: "border-zinc-700 text-zinc-300 hover:bg-zinc-700/40")]}>{q.text}</.link>
      </nav>
      <div :if={@dock.question} class="mt-5 min-w-0">
        <h3 class="break-words text-base font-semibold">{@dock.question.text}</h3>
        <p id="dock-status" role="status" class="mt-2 text-xs text-zinc-400">{status(@dock.question.state)}</p>
        <p :if={@dock.question.error} role="alert" class="mt-3 break-words text-sm text-red-300">{@dock.question.error}</p>
        <p :if={@dock.text != ""} class="mt-4 text-xs font-medium uppercase tracking-wide text-zinc-500">Answer preview</p>
        <p :if={@dock.text != ""} id="dock-answer" class="mt-2 whitespace-pre-wrap break-words text-sm leading-6 text-zinc-200">{String.slice(@dock.text, 0, 900)}{if String.length(@dock.text) > 900, do: "…"}</p>
        <p :if={@state == :running && @dock.text == ""} class="mt-4 text-sm text-zinc-400">Checking the log. The answer will appear as it is written.</p>
      </div>
      <div :if={is_nil(@dock.question)} class="mt-5">
        <h3 class="text-sm font-medium">{if @questions == [], do: "No questions about this pull yet", else: "Choose a saved question"}</h3>
        <p class="mt-2 text-sm leading-6 text-zinc-400">Use a built-in question or write your own. Asking starts only after you submit.</p>
      </div>
      <div class="mt-5 flex flex-wrap gap-x-5 gap-y-3 text-sm">
        <.link id="open-full-analysis" navigate={~p"/analysis?#{full_params(@entry, @dock.question)}"} class="text-blue-400 hover:text-blue-300">Open full analysis →</.link>
        <.link id="dock-ask" navigate={@picker} class="text-zinc-300 hover:text-zinc-100">Ask a question</.link>
      </div>
    </aside>
    """
  end

  defp full_params(entry, nil), do: %{log: entry.log.id, scope: entry.scope.key}
  defp full_params(entry, question), do: %{log: entry.log.id, question: question.id}
  defp status("answered"), do: "Answered"
  defp status("judged"), do: "Reviewed"
  defp status("failed"), do: "Analysis failed"
  defp status("cancelled"), do: "Cancelled"
  defp status("limit_hit"), do: "Stopped at a limit"
  defp status(_), do: "Examining the log"
end
