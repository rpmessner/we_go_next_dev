defmodule WeGoNextWeb.AnalysisLive.Index do
  @moduledoc "One answer at a time, navigated through a durable log / encounter / pull tree."
  use WeGoNextWeb, :live_view
  alias WeGoNext.{Accounts, Analysis, CombatLogFile, FileWatcher}
  alias WeGoNext.Analysis.{AnswerReview, BuiltInQuestions, Page}
  import WeGoNextWeb.AnalysisLive.AnswerComponents
  alias WeGoNextWeb.AnalysisLive.PageState
  import WeGoNextWeb.AnalysisLive.QuestionControls, only: [controls: 1]
  alias WeGoNextWeb.AnalysisEntry

  @impl true
  def mount(_params, _session, socket) do
    user = Accounts.get_or_create_default_user()

    {:ok,
     assign(socket,
       page_title: "Analysis",
       logs: Page.logs(user.id),
       log: nil,
       questions: [],
       scopes: [],
       scope_key: "night",
       subscribed: MapSet.new(),
       page_state: :no_log,
       page: PageState.initial(),
       question_text: "",
       model: "",
       form_error: nil,
       review: AnswerReview.load(nil),
       verdict_message: nil
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    entry =
      if params["picker"] == "1",
        do: Map.take(params, ~w(picker return_to scope mechanic boss)),
        else: %{}

    log =
      if entry["mechanic"] && is_nil(params["log"]),
        do: nil,
        else: select_log(socket.assigns.logs, params["log"])

    questions = Page.questions(log)

    scopes =
      Page.scopes(log, questions)
      |> AnalysisEntry.mechanic_scope(entry["mechanic"], entry["boss"])

    question = Enum.find(questions, &(&1.id == params["question"]))

    scope_key = entry_scope_key(scopes, question, entry, params["scope"])

    scope_key = if Enum.any?(scopes, &(&1.key == scope_key)), do: scope_key, else: "night"

    {:noreply,
     socket
     |> assign(
       log: log,
       entry: entry,
       entry_origin: AnalysisEntry.origin(entry["return_to"]),
       scopes: scopes,
       questions: questions,
       scope_key: scope_key,
       form_error: nil
     )
     |> subscribe(questions)
     |> project(log, question)
     |> enter_picker(entry)}
  end

  @impl true
  def handle_event("select_log", %{"log" => id}, socket),
    do:
      {:noreply,
       push_patch(socket, to: ~p"/analysis?#{Map.put(socket.assigns.entry, "log", id)}")}

  def handle_event("edit_question", %{"question" => params}, socket) do
    {:noreply,
     assign(socket,
       question_text: params["text"] || "",
       model: params["model"] || "",
       form_error: nil
     )}
  end

  def handle_event("open_question_picker", _, socket),
    do: {:noreply, page_event(socket, :open_picker, nil)}

  def handle_event("cancel_question_picker", _, socket),
    do: {:noreply, page_event(socket, :cancel_picker, nil)}

  def handle_event("choose_question", %{"id" => id}, socket),
    do: {:noreply, socket |> page_event(:choose_question, id) |> assign(:form_error, nil)}

  def handle_event("ask", %{"question" => params}, %{assigns: %{page: %{choice: id}}} = socket)
      when id != "free_text" do
    scope = composer_scope(socket)

    with {:ok, text, opts} <- BuiltInQuestions.prepare(id, scope.scope),
         {:ok, model} <- builtin_model(opts, params["model"]) do
      ask(socket, scope.scope, text, model, opts)
    else
      {:error, reason} -> {:noreply, assign(socket, :form_error, reason)}
    end
  end

  def handle_event("ask", %{"question" => params}, socket) do
    text = String.trim(params["text"] || "")
    scope = composer_scope(socket)

    cond do
      is_nil(scope) ->
        {:noreply, assign(socket, :form_error, "Choose an imported log first.")}

      text == "" ->
        {:noreply, assign(socket, :form_error, "Enter a question about this log.")}

      params["model"] not in Analysis.models() ->
        {:noreply, assign(socket, :form_error, "Choose a model for this question.")}

      true ->
        ask(socket, scope.scope, text, params["model"])
    end
  end

  def handle_event("question_control", %{"action" => action}, socket)
      when action in ~w(cancel continue retry) do
    question = socket.assigns.page.question
    event = Map.fetch!(%{"cancel" => :cancel, "continue" => :continue, "retry" => :retry}, action)
    opts = Application.get_env(:we_go_next, :analysis_question_options, [])

    if question do
      case Analysis.question_event(question.id, event, opts) do
        :ok -> {:noreply, project(socket, socket.assigns.log, Analysis.get_question(question.id))}
        {:error, reason} -> {:noreply, put_flash(socket, :error, reason)}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("follow_up", _, socket),
    do: {:noreply, socket |> page_event(:follow_up, nil) |> assign(:form_error, nil)}

  def handle_event("answer_tab", %{"tab" => tab}, socket),
    do: {:noreply, page_event(socket, :tab, tab)}

  def handle_event("inspect_evidence", %{"citation" => citation}, socket) do
    rows = Enum.filter(socket.assigns.review.evidence, &String.contains?(citation, &1.tool))

    entry = %{
      tool: citation,
      row: Enum.map(rows, & &1.row),
      source: Enum.map(rows, & &1.source),
      recap_entries: rows |> Enum.filter(& &1.recap) |> Enum.uniq_by(& &1.recap),
      recap: nil
    }

    {:noreply, page_event(socket, :inspect, entry)}
  end

  def handle_event("inspect_evidence", %{"index" => index}, socket) do
    case Integer.parse(index) do
      {n, ""} when n >= 0 ->
        row = Enum.at(socket.assigns.review.evidence, n)
        {:noreply, page_event(socket, :inspect, row)}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("close_inspector", _, socket),
    do: {:noreply, page_event(socket, :close_inspector, nil)}

  def handle_event("record_verdict", %{"verdict" => params}, socket) do
    case socket.assigns.page.question do
      nil ->
        {:noreply, socket}

      question ->
        case AnswerReview.record(question, params["value"], params["correction"] || "") do
          {:ok, _} ->
            question = Analysis.get_question(question.id)

            {:noreply,
             socket
             |> project(socket.assigns.log, question)
             |> assign(:verdict_message, "Verdict recorded")}

          {:error, reason} ->
            {:noreply, assign(socket, :verdict_message, reason)}
        end
    end
  end

  @impl true
  def handle_info({:analysis_question, id, {:text_delta, text}}, socket) do
    {:ok, state, page, []} = delta(socket, id, text)
    {:noreply, assign(socket, page_state: state, page: page)}
  end

  def handle_info({:analysis_question, _id, _event}, socket) do
    questions = Page.questions(socket.assigns.log)
    selected = socket.assigns.page.question
    question = if selected, do: Enum.find(questions, &(&1.id == selected.id))
    {:noreply, socket |> assign(:questions, questions) |> project(socket.assigns.log, question)}
  end

  defp delta(socket, id, text) do
    case PageState.step(socket.assigns.page_state, :delta, %{
           socket.assigns.page
           | input: {id, text}
         }) do
      {:ok, state, page, _effects} -> {:ok, state, page, []}
    end
  end

  defp composer_scope(socket) do
    case Enum.find(socket.assigns.questions, &(&1.id == socket.assigns.page.parent)) do
      nil -> Enum.find(socket.assigns.scopes, &(&1.key == socket.assigns.scope_key))
      parent -> %{scope: parent.scope}
    end
  end

  defp builtin_model(opts, model) do
    cond do
      opts[:kind] == :builtin -> {:ok, WeGoNext.Analysis.Provider.default_model()}
      model in Analysis.models() -> {:ok, model}
      true -> {:error, "Choose a model for this guided question."}
    end
  end

  defp ask(socket, scope, text, model, extra \\ []) do
    opts =
      Application.get_env(:we_go_next, :analysis_question_options, [])
      |> Keyword.merge(extra)
      |> Keyword.put(:parent_question_id, socket.assigns.page.parent)

    case Analysis.ask(scope, text, Keyword.merge(opts, model: model, subscribe: true)) do
      {:ok, question, _pid} ->
        {:noreply,
         socket
         |> assign(
           question_text: "",
           form_error: nil,
           subscribed: MapSet.put(socket.assigns.subscribed, question.id)
         )
         |> show_created_question(question)}

      {:error, reason} ->
        {:noreply, assign(socket, :form_error, reason)}
    end
  end

  defp project(socket, log, question) do
    {:ok, state, page, [:restore]} =
      PageState.step(socket.assigns.page_state, :snapshot, %{
        socket.assigns.page
        | input: %{log: log, question: question, scope: socket.assigns.scope_key}
      })

    assign(socket,
      page_state: state,
      page: page,
      review: AnswerReview.load(question),
      verdict_message:
        if(
          socket.assigns.page.question && question &&
            socket.assigns.page.question.id == question.id,
          do: socket.assigns.verdict_message
        )
    )
  end

  defp page_event(socket, event, input) do
    {:ok, state, page, effects} =
      PageState.step(socket.assigns.page_state, event, %{socket.assigns.page | input: input})

    socket = assign(socket, page_state: state, page: page)
    if :return_to_origin in effects, do: push_navigate(socket, to: page.origin), else: socket
  end

  defp enter_picker(socket, %{"picker" => "1"}) do
    page_event(socket, :enter_picker, socket.assigns.entry_origin)
  end

  defp enter_picker(socket, _), do: socket

  defp show_created_question(socket, question) do
    to = AnalysisEntry.destination(socket.assigns.page.origin, socket.assigns.log, question)

    if String.starts_with?(to, "/encounters/"),
      do: push_navigate(socket, to: to),
      else: push_patch(socket, to: to)
  end

  defp subscribe(socket, questions) do
    ids = MapSet.new(questions, & &1.id)

    if connected?(socket) do
      for id <- MapSet.difference(ids, socket.assigns.subscribed),
          do: Analysis.subscribe_question(id)

      for id <- MapSet.difference(socket.assigns.subscribed, ids),
          do: Phoenix.PubSub.unsubscribe(WeGoNext.PubSub, Analysis.QuestionRunner.topic(id))
    end

    assign(socket, :subscribed, ids)
  end

  defp entry_scope_key(scopes, nil, %{"mechanic" => mechanic} = entry, _) do
    boss = if entry["boss"] in [nil, ""], do: nil, else: entry["boss"]

    case Enum.find(scopes, &(&1.scope["mechanic"] == mechanic and &1.scope["boss"] == boss)) do
      nil -> "night"
      scope -> scope.key
    end
  end

  defp entry_scope_key(_scopes, nil, _entry, scope), do: scope || "night"
  defp entry_scope_key(scopes, question, _entry, _scope), do: Page.scope_key(question, scopes)

  defp select_log(logs, nil) do
    displayed = FileWatcher.displayed_file()
    Enum.find(logs, &(displayed && &1.id == displayed.id)) || List.first(logs)
  end

  defp select_log(logs, id), do: Enum.find(logs, &(to_string(&1.id) == id))

  defp questions_at(questions, scopes, key), do: Page.tree(questions, scopes, key)

  defp selected?(nil, _), do: false
  defp selected?(question, id), do: question.id == id
  defp scope_label(scopes, key), do: Enum.find(scopes, &(&1.key == key)).label
  defp model_label("claude-opus-5-5"), do: "Claude Opus 5.5"
  defp model_label("gpt-6-astra"), do: "Codex Astra"
  defp model_label(model), do: model
  defp count_label(count, noun), do: "#{count} #{noun}#{if count == 1, do: "", else: "s"}"
  defp status("draft"), do: "Starting"
  defp status("thinking"), do: "Examining the log"
  defp status("calling_tool"), do: "Checking evidence"
  defp status("writing"), do: "Writing the answer"
  defp status("computing"), do: "Computing"
  defp status("answered"), do: "Answered"
  defp status("judged"), do: "Reviewed"
  defp status("limit_hit"), do: "Stopped at a limit"
  defp status("cancelled"), do: "Cancelled"
  defp status(_), do: "Analysis failed"

  @impl true
  def render(assigns) do
    assigns =
      assigns
      |> assign(:builtin, BuiltInQuestions.fetch(assigns.page.choice))
      |> assign(:lineage, Page.lineage(assigns.questions, assigns.page.question))
      |> assign(:follow_up_parent, Enum.find(assigns.questions, &(&1.id == assigns.page.parent)))

    ~H"""
    <header class="mb-8 flex flex-wrap items-center justify-between gap-4">
      <h1 class="text-2xl font-bold text-wow-gold">Analysis</h1>
      <nav aria-label="Main navigation" class="flex flex-wrap gap-4 text-sm text-zinc-400">
        <.link navigate={~p"/"} class="hover:text-zinc-200">Encounters</.link>
        <.link navigate={~p"/logs"} class="hover:text-zinc-200">Logs</.link>
        <span aria-current="page" class="text-zinc-100">Analysis</span>
        <.link navigate={~p"/failures"} class="hover:text-zinc-200">Failures</.link>
        <.link navigate={~p"/settings"} class="hover:text-zinc-200">Settings</.link>
      </nav>
    </header>
    <form :if={@logs != []} phx-change="select_log" class="mb-6">
      <label for="analysis-log" class="mb-2 block text-sm font-medium text-zinc-300">Raid night / log</label>
      <select id="analysis-log" name="log" class="w-full rounded-lg border-zinc-700 bg-zinc-800 text-zinc-100">
        <option value="" disabled selected={is_nil(@log)}>Choose an imported log</option>
        <option :for={log <- @logs} value={log.id} selected={@log && @log.id == log.id}>
          {CombatLogFile.raid_night_name(log)} · {Path.basename(log.file_path)}
        </option>
      </select>
    </form>
    <.link :if={@page_state == :no_log && @entry_origin} id="cancel-entry" navigate={@entry_origin} class="mb-4 inline-block text-sm text-zinc-400">Cancel</.link>
    <p :if={@entry["mechanic"]} id="entry-mechanic" class="mb-4 break-words text-sm text-zinc-300">Ask about {@entry["mechanic"]}<span :if={@entry["boss"]}> · {@entry["boss"]}</span>. Choose the raid log to investigate.</p>
    <section :if={@page_state == :no_log} id="analysis-no-log" class="rounded-xl border border-zinc-700 bg-zinc-800/50 px-8 py-12 text-center">
      <h2 class="text-lg font-semibold">Choose an imported log</h2>
      <p class="mx-auto mt-2 max-w-lg text-sm text-zinc-400">Analysis works over a raid night’s imported combat log. Import a log, then ask about the night, an encounter, or a pull.</p>
      <.link navigate={~p"/logs"} class="mt-6 inline-block text-sm text-blue-400 hover:text-blue-300">Open Logs →</.link>
    </section>
    <div :if={@log} class={["grid items-start gap-6", @entry == %{} && "md:grid-cols-[17rem_minmax(0,1fr)]"]}>
      <aside :if={@entry == %{}} id="question-tree" aria-label="Questions by scope" class="min-w-0 rounded-xl border border-zinc-700 bg-zinc-800/40 p-3">
        <h2 class="px-2 pb-3 pt-1 text-xs font-semibold uppercase tracking-wide text-zinc-400">{CombatLogFile.raid_night_name(@log)}</h2>
        <div :for={scope <- @scopes} data-scope={scope.key} class="min-w-0" style={"margin-left: #{scope.depth * 10}px"}>
          <.link patch={~p"/analysis?#{%{log: @log.id, scope: scope.key}}"}
            class={["my-1 block break-words rounded-md px-2 py-2 text-sm hover:bg-zinc-700/60", @scope_key == scope.key && is_nil(@page.question) && "bg-zinc-700/60 text-zinc-100", "text-zinc-300"]}>
            {scope.label}
          </.link>
          <.link :for={{question, depth} <- questions_at(@questions, @scopes, scope.key)}
            id={"question-#{question.id}"} patch={~p"/analysis?#{%{log: @log.id, question: question.id}}"}
            title={question.text} data-parent-question={question.parent_question_id} data-question-depth={depth} style={"margin-left: #{8 + min(depth, 4) * 10}px"}
            aria-current={if selected?(@page.question, question.id), do: "true", else: "false"}
            class={["ml-2 mb-1 block break-words rounded-md border-l-2 px-3 py-2 text-sm hover:bg-zinc-700/60", if(selected?(@page.question, question.id), do: "border-blue-400 bg-zinc-700/60 text-zinc-100", else: "border-zinc-600 text-zinc-400")] }>
            <span class="line-clamp-3">{question.text}</span>
            <span class="mt-1 block text-xs text-zinc-400">{status(question.state)}</span>
          </.link>
        </div>
        <p :if={@questions == []} class="px-2 py-4 text-xs leading-5 text-zinc-500">No questions yet. Select a scope, then ask your first question.</p>
      </aside>
      <div class="min-w-0 space-y-6">
        <nav id="analysis-breadcrumb" aria-label="Analysis breadcrumb" class="flex min-w-0 flex-wrap items-center gap-2 text-xs text-zinc-400">
          <span :for={scope <- Page.scope_path(@scopes, @scope_key)} class="flex min-w-0 max-w-full items-center gap-2"><span :if={scope.key != "night"} aria-hidden="true">/</span><.link patch={~p"/analysis?#{%{log: @log.id, scope: scope.key}}"} title={scope.label} class="min-w-0 max-w-48 truncate text-blue-400">{if scope.key == "night", do: CombatLogFile.raid_night_name(@log), else: scope.label}</.link></span>
          <span :for={question <- @lineage} class="flex min-w-0 max-w-full items-center gap-2"><span aria-hidden="true">/</span><.link patch={~p"/analysis?#{%{log: @log.id, question: question.id}}"} aria-current={if selected?(@page.question, question.id), do: "page"} title={question.text} class="min-w-0 max-w-48 truncate text-blue-400">{question.text}</.link></span>
        </nav>
        <section :if={@page.question} id="selected-question" class="min-w-0 rounded-xl border border-zinc-700 bg-zinc-800/40 p-6">
          <p class="mb-2 break-words text-xs font-medium uppercase tracking-wide text-zinc-400">{scope_label(@scopes, @scope_key)}</p>
          <h2 class="break-words text-xl font-semibold leading-7">{@page.question.text}</h2>
          <div id="analysis-progress" role="status" class="mt-4 flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-zinc-400">
            <span class="text-zinc-300">{status(@page.question.state)}</span>
            <span :if={@page.question.lifecycle["regime"] != "question"}>{count_label(@page.question.lifecycle["model_calls"] || 0, "completed request")}</span>
            <span :if={@page.question.lifecycle["regime"] == "question"}>Cost unknown · { @page.question.lifecycle["token_used"] || 0 } / { @page.question.lifecycle["cap"] } question tokens</span>
            <span>{count_label(length(@review.calls), "evidence check")}</span>
            <span>{if @page.question.lifecycle["kind"] == "builtin", do: "Built-in · no model", else: @page.question.model}</span>
          </div>
          <.controls question={@page.question} />
          <p :if={@page.question.error} role="alert" class="mt-4 break-words rounded-lg border border-red-800 bg-red-950/40 p-3 text-sm text-red-200">{@page.question.error}</p>
          <.answer_details page={@page} review={@review} page_state={@page_state} verdict_message={@verdict_message} log={@log} />
          <button :if={@page_state == :answered} id="ask-follow-up" type="button" phx-click="follow_up" class="mt-5 rounded-lg border border-zinc-600 px-4 py-2 text-sm text-blue-400 hover:bg-zinc-700">Ask a follow-up</button>
          <p :if={@page_state == :running && @page.text == ""} class="mt-4 text-sm text-zinc-400">Checking the log. The answer will appear here as it is written.</p>
        </section>
        <section :if={is_nil(@page.question) && @entry == %{}} id="analysis-empty" class="rounded-xl border border-zinc-700 bg-zinc-800/40 p-6">
          <h2 class="text-xl font-semibold">Ask about this raid night</h2>
          <p class="mt-2 text-sm leading-6 text-zinc-400">Look into a wipe, compare attempts, or check a player’s mechanic mistakes. Answers can take a few minutes. Select a question in the tree to return to it.</p>
        </section>
        <section class="rounded-xl border border-zinc-700 bg-zinc-800/40 p-6">
          <div class="mb-4 flex flex-wrap items-center justify-between gap-3"><h2 class="text-sm font-medium">Ask about {scope_label(@scopes, @scope_key)}</h2><button :if={!@page.picker} id="open-question-picker" type="button" phx-click="open_question_picker" class="text-sm text-blue-400">Choose a question</button></div>
          <button :if={@page.picker && @entry_origin} id="cancel-entry-picker" type="button" phx-click="cancel_question_picker" class="mb-4 text-sm text-zinc-400 hover:text-zinc-200">Cancel · return to {if String.starts_with?(@entry_origin, "/encounters/"), do: "the pull", else: if(String.starts_with?(@entry_origin, "/tonight"), do: "Tonight", else: "Failures")}</button>
          <section :if={@page.picker} id="question-picker" aria-label="Choose a question" class="space-y-2">
            <div :for={question <- BuiltInQuestions.all()} data-builtin={question.id} class="rounded-lg border border-zinc-700 p-3">
              <button id={"builtin-#{question.id}"} type="button" phx-click="choose_question" phx-value-id={question.id} class="text-left text-sm font-medium text-blue-400">{question.title}</button>
              <p class="mt-1 text-xs leading-5 text-zinc-400">{if BuiltInQuestions.deterministic?(question), do: "Instant Tool result · no model", else: "Guided analysis · model required"} · {Enum.join(question.scopes, ", ")}</p>
            </div>
            <div class="flex flex-wrap gap-4 pt-2"><button id="choose-free-text" type="button" phx-click="choose_question" phx-value-id="free_text" class="text-sm text-blue-400">Write my own question</button><button id="cancel-question-picker" type="button" phx-click="cancel_question_picker" class="text-sm text-zinc-400">Cancel</button></div>
          </section>
          <p :if={@follow_up_parent} id="follow-up-context" class="mb-4 break-words rounded-lg border-l-2 border-blue-500 pl-3 text-sm text-zinc-400">Follow-up to: {@follow_up_parent.text}. Scope is inherited; the prior answer is context, not new evidence.</p>
          <form :if={!@page.picker} id="ask-question" phx-submit="ask" phx-change="edit_question" class="space-y-4">
            <div :if={@builtin} id="builtin-selection" class="rounded-lg border border-zinc-700 p-3"><h3 class="break-words text-sm font-medium">{@builtin.title}</h3><p class="mt-2 text-sm text-zinc-400">{@builtin.note}</p><p class="mt-2 break-words text-xs text-zinc-500">{if BuiltInQuestions.deterministic?(@builtin), do: "Tool: #{@builtin.tool} · no model calls", else: "Playbook: #{@builtin.playbook} · Tools: #{Enum.join(@builtin.tools, ", ")}"}</p><input type="hidden" name="question[builtin]" value={@builtin.id} /></div>
            <div :if={is_nil(@builtin)}>
              <label for="question-text" class="mb-2 block text-sm font-medium text-zinc-200">{if @follow_up_parent, do: "Follow-up question", else: "New question"} · {scope_label(@scopes, @scope_key)}</label>
              <textarea id="question-text" name="question[text]" required rows="3" maxlength="12000" placeholder="What kept killing us on these pulls?" class="w-full rounded-lg border-zinc-600 bg-zinc-900 text-sm text-zinc-100 placeholder:text-zinc-500">{@question_text}</textarea>
            </div>
            <div class="flex flex-wrap items-end justify-between gap-4">
              <div :if={is_nil(@builtin) || !BuiltInQuestions.deterministic?(@builtin)} class="min-w-0 flex-1">
                <label for="question-model" class="mb-2 block text-xs text-zinc-400">Model for this question</label>
                <select id="question-model" name="question[model]" required class="w-full rounded-lg border-zinc-600 bg-zinc-900 text-sm text-zinc-100">
                  <option value="" selected={@model == ""}>Choose a model</option>
                  <option :for={model <- Analysis.models()} value={model} selected={@model == model}>{model_label(model)}</option>
                </select>
              </div>
              <button type="submit" phx-disable-with="Starting…" class="rounded-lg bg-blue-600 px-5 py-2.5 text-sm font-medium text-white hover:bg-blue-500 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-400">{if @builtin && BuiltInQuestions.deterministic?(@builtin), do: "Run", else: "Ask"}</button>
            </div>
            <p :if={@model == "gpt-6-astra"} class="text-xs text-zinc-400">Subscription · whole-question limits · cost unknown.</p>
            <p :if={@form_error} id="question-error" role="alert" class="break-words text-sm text-red-300">{@form_error}</p>
          </form>
        </section>
      </div>
    </div>
    """
  end
end
