defmodule WeGoNextWeb.TonightLive do
  @moduledoc "Between-pull cards driven by ingest/watch PubSub, never a browser poll."
  use WeGoNextWeb, :live_view
  import Ecto.Query
  alias WeGoNext.{Accounts, CombatLogFile, FileWatcher, Repo, Tonight}
  alias WeGoNextWeb.AnalysisEntry

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(WeGoNext.PubSub, "encounters")
      Phoenix.PubSub.subscribe(WeGoNext.PubSub, "pull_pipeline")
      FileWatcher.subscribe_display_changes()
    end

    {:ok,
     assign(socket,
       page_title: "Tonight",
       user: Accounts.get_or_create_default_user(),
       file: nil,
       cards: [],
       repeating: [],
       logs: [],
       pinned: false,
       watching: false
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    logs = logs(socket.assigns.user.id)
    file = select_file(params["log"], logs)

    {:noreply,
     socket |> assign(logs: logs, file: file, pinned: Map.has_key?(params, "log")) |> reload()}
  end

  @impl true
  def handle_event("select_log", %{"log" => id}, socket),
    do: {:noreply, push_patch(socket, to: ~p"/tonight?#{%{log: id}}")}

  @impl true
  def handle_info({:pull_pipeline, id, :open_pull, meta}, %{assigns: %{file: %{id: id}}} = socket) do
    socket = reload(socket)

    cards =
      if meta && not Enum.any?(socket.assigns.cards, &(&1.key == meta.start_byte)),
        do: socket.assigns.cards ++ [Tonight.progress_card(meta)],
        else: socket.assigns.cards

    {:noreply, assign(socket, cards: cards)}
  end

  def handle_info(
        {:pull_pipeline, id, _event, %{fight_time_ms: ms, success: false} = meta},
        %{assigns: %{file: %{id: id}}} = socket
      )
      when is_integer(ms) and ms < 10_000 do
    skipped =
      meta
      |> Tonight.progress_card()
      |> Tonight.apply_event(:encounter_end)
      |> Tonight.apply_event(:imported_short_reset)

    {:noreply, assign(socket, cards: Enum.reject(socket.assigns.cards, &(&1.key == skipped.key)))}
  end

  def handle_info({:pull_pipeline, id, event, meta}, %{assigns: %{file: %{id: id}}} = socket) do
    cards = socket.assigns.cards
    card = Enum.find(cards, &(&1.key == meta.start_byte)) || Tonight.progress_card(meta)
    card = restart(card, event, meta) |> Tonight.apply_event(event)
    card = %{card | error: meta[:error] || card.error}
    cards = Enum.reject(cards, &(&1.key == card.key)) ++ [card]
    socket = assign(socket, cards: Enum.reject(cards, &(&1.phase == :skipped)))

    if event == :checks_done do
      socket = reload(socket)

      cards = Enum.map(socket.assigns.cards, &preserve_stale(&1, card))

      {:noreply, assign(socket, cards: cards)}
    else
      {:noreply, socket}
    end
  end

  def handle_info(:rules_changed, socket) do
    cards = Enum.map(socket.assigns.cards, &Tonight.apply_event(&1, :rules_changed))
    {:noreply, assign(socket, cards: cards, repeating: [])}
  end

  def handle_info({:gold_rebuilt, _id}, socket) do
    # Ingest emits its own built/checks_done after updating the durable marker.
    {:noreply, refresh_finished(socket)}
  end

  def handle_info({:watch_changed, _}, socket), do: {:noreply, watch_changed(socket)}
  def handle_info({:watch_stopped, _, _}, socket), do: {:noreply, reload(socket)}
  def handle_info({:log_rotated, _, _}, socket), do: {:noreply, watch_changed(socket)}
  def handle_info({:encounters_loaded, _}, socket), do: {:noreply, reload(socket)}
  def handle_info(:display_changed, socket), do: {:noreply, watch_changed(socket)}
  def handle_info(_message, socket), do: {:noreply, socket}

  defp preserve_stale(fresh, %{phase: :stale} = previous) when fresh.key == previous.key,
    do: %{fresh | phase: previous.phase, ctx: previous.ctx}

  defp preserve_stale(fresh, _previous), do: fresh

  defp restart(card, :encounter_end, meta)
       when card.phase in [:ready, :ready_partial, :stale, :failed],
       do: Tonight.progress_card(meta)

  defp restart(card, _, _), do: card

  defp refresh_finished(socket) do
    if Enum.any?(
         socket.assigns.cards,
         &(&1.phase in [:importing, :projecting, :building_gold, :checking])
       ), do: socket, else: reload(socket)
  end

  defp watch_changed(socket) do
    logs = logs(socket.assigns.user.id)
    file = if socket.assigns.pinned, do: socket.assigns.file, else: select_file(nil, logs)
    socket |> assign(logs: logs, file: file) |> reload()
  end

  defp reload(socket) do
    page = Tonight.load(socket.assigns.file)
    watched = FileWatcher.current_file()
    watching = watched && socket.assigns.file && watched.id == socket.assigns.file.id
    cards = with_open_pull(page.cards, socket.assigns.file, watching)
    assign(socket, cards: cards, repeating: page.repeating, watching: !!watching)
  end

  defp with_open_pull(cards, file, true) do
    case WeGoNext.Tonight.OpenPull.read(file) do
      nil -> cards
      meta -> cards ++ [Tonight.progress_card(meta)]
    end
  end

  defp with_open_pull(cards, _, _), do: cards

  defp logs(user_id),
    do: Repo.all(from(f in CombatLogFile, where: f.user_id == ^user_id, order_by: [desc: f.id]))

  defp select_file(nil, logs) do
    preferred = FileWatcher.current_file() || FileWatcher.displayed_file()
    Enum.find(logs, &(preferred && &1.id == preferred.id)) || List.first(logs)
  end

  defp select_file(id, logs), do: Enum.find(logs, &(to_string(&1.id) == id))

  @impl true
  def render(assigns) do
    ~H"""
    <div id="tonight" class="space-y-6">
      <header class="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
        <div class="min-w-0">
          <h1 class="text-2xl font-bold text-wow-gold">Tonight</h1>
          <p class="mt-1 text-sm text-zinc-400">The night so far. Checks run as each pull ends.</p>
        </div>
        <nav aria-label="Main navigation" class="flex flex-wrap gap-4 text-sm text-zinc-400">
          <.link navigate={~p"/"} class="hover:text-zinc-200">Encounters</.link>
          <.link navigate={~p"/logs"} class="hover:text-zinc-200">Logs</.link>
          <.link navigate={~p"/analysis"} class="hover:text-zinc-200">Analysis</.link>
          <.link navigate={~p"/failures"} class="hover:text-zinc-200">Failures</.link>
          <.link navigate={~p"/settings"} class="hover:text-zinc-200">Settings</.link>
        </nav>
      </header>

      <section class="rounded-lg border border-zinc-700 bg-zinc-800 p-4 space-y-3">
        <form phx-change="select_log">
          <label for="tonight-log" class="block text-xs font-medium uppercase tracking-wide text-zinc-400">Raid log</label>
          <select id="tonight-log" name="log" class="mt-2 w-full min-w-0 rounded border border-zinc-700 bg-zinc-900 text-sm text-zinc-100">
            <option :if={@logs == []} value="">No imported logs</option>
            <option :for={file <- @logs} value={file.id} selected={@file && file.id == @file.id}>{Path.basename(file.file_path)}</option>
          </select>
        </form>
        <p id="tonight-watch-status" class="text-xs text-zinc-400">
          {if @watching, do: "Watching · new pulls appear automatically", else: "Not watching this log · showing imported pulls"}
        </p>
      </section>

      <section id="tonight-repeating" class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
        <h2 class="text-sm font-semibold text-zinc-100">Repeating tonight</h2>
        <p class="mt-1 text-xs text-zinc-400">Killing blows recurring across wipes of the same boss · all player deaths. Not proof of the first mistake.</p>
        <p :if={@repeating == []} class="mt-4 text-sm text-zinc-400">No repeating killing blows in current checks yet.</p>
        <div :for={boss <- @repeating} class="mt-4">
        <h3 class="break-words text-xs font-semibold tracking-wide text-wow-gold">{boss.encounter_name}</h3>
        <ul class="mt-2 divide-y divide-zinc-700">
          <li :for={blow <- Enum.take(boss.blows, 3)} class="flex items-baseline justify-between gap-4 py-2 text-sm">
            <span class="min-w-0 break-words line-clamp-2" title={spell_name(blow)}>{spell_name(blow)}</span>
            <span class="shrink-0 text-zinc-400">{blow.pulls} wipes</span>
          </li>
        </ul>
        <div :if={length(boss.blows) > 3} class="mt-3 text-sm text-zinc-400">
          <button type="button" id={"repeats-toggle-#{boss.encounter_id}"} aria-expanded="false" aria-controls={"repeats-extra-#{boss.encounter_id}"}
            phx-click={JS.toggle(to: "#repeats-extra-#{boss.encounter_id}") |> JS.toggle_attribute({"aria-expanded", "true", "false"}, to: "#repeats-toggle-#{boss.encounter_id}")}
            class="text-left hover:text-zinc-200">
            <span aria-hidden="true">▸</span> {length(boss.blows) - 3} more recurring killing blows
          </button>
          <ul id={"repeats-extra-#{boss.encounter_id}"} class="hidden mt-2 divide-y divide-zinc-700">
            <li :for={blow <- Enum.drop(boss.blows, 3)} class="flex items-baseline justify-between gap-4 py-2 text-sm">
              <span class="min-w-0 break-words">{spell_name(blow)}</span>
              <span class="shrink-0">{blow.pulls} wipes</span>
            </li>
          </ul>
        </div>
        </div>
      </section>

      <section aria-labelledby="pulls-heading" class="space-y-3">
        <h2 id="pulls-heading" class="text-sm font-semibold text-zinc-300">Pulls <span class="text-zinc-500">({length(@cards)})</span></h2>
        <div :if={@cards == []} id="tonight-empty" class="rounded-lg border border-dashed border-zinc-700 p-8 text-center">
          <p class="text-sm text-zinc-300">{if @file, do: "Waiting for the first pull", else: "Start with a raid log"}</p>
          <p class="mt-2 text-xs text-zinc-400">{if @file, do: "Completed pulls appear after their checks. Resets under 10 seconds stay out of the night.", else: "Import a log from any supported client in Logs, then return here."}</p>
        </div>
        <article :for={card <- @cards} id={"pull-#{card.key}"} data-phase={card.phase} class="rounded-lg border border-zinc-700 bg-zinc-800 p-4 sm:p-5">
          <div class="flex flex-wrap items-start justify-between gap-3">
            <div class="min-w-0 flex-1">
              <h3 class="break-words font-semibold text-zinc-100">{card.name}</h3>
              <p class="mt-1 text-xs text-zinc-400">{if card.number, do: "Pull #{card.number} · "}{card.outcome}{if card.duration_ms, do: " · #{clock(card.duration_ms)}"}</p>
            </div>
            <span class="rounded border border-zinc-600 px-2 py-1 text-xs text-zinc-300">{phase_label(card.phase)}</span>
          </div>
          <div :if={card.phase == :ready} class="mt-5 grid gap-5 sm:grid-cols-3">
            <div class="min-w-0">
              <p class="text-xs text-zinc-400">First deciding death</p>
              <p class="mt-1 break-words text-sm">{if card.first_death, do: card.first_death.player_name || card.first_death.player_guid, else: "No deciding death"}</p>
              <p :if={card.first_death} class="mt-1 text-xs text-zinc-500">{clock(card.first_death.died_at_ms_into_fight)} · before the final 30 seconds</p>
            </div>
            <div class="min-w-0">
              <p class="text-xs text-zinc-400">Top killing blow · all deaths</p>
              <p class="mt-1 break-words text-sm">{if card.top_blow, do: spell_name(card.top_blow), else: "No recorded killing blow"}</p>
              <p :if={card.top_blow} class="mt-1 text-xs text-zinc-500">{card.top_blow.count} {if card.top_blow.count == 1, do: "death", else: "deaths"}</p>
            </div>
            <div class="min-w-0">
              <p class="text-xs text-zinc-400">Boss health{if card.outcome == "Wipe", do: " · last observed"}</p>
              <p :if={is_nil(card.boss_remaining)} class="mt-1 text-sm text-zinc-500">Boss health unavailable</p>
              <p :if={card.outcome == "Kill" and is_number(card.boss_remaining)} class="mt-1 text-sm text-zinc-100">Killed</p>
              <p :if={card.outcome != "Kill" and is_number(card.boss_remaining)} class="mt-1 text-sm text-zinc-100">{percent(card.boss_remaining)} remaining</p>
              <p :if={is_number(card.night_best)} class="mt-1 text-xs text-zinc-400">
                Night best wipe · {percent(card.night_best)}<span :if={card.best_pull} class="text-wow-gold"> · Best wipe</span>
              </p>
            </div>
          </div>
          <p :if={card.phase == :stale} class="mt-4 text-sm text-amber-200">Checks are stale. Reimport this log to refresh silver observations, then rebuild its checks.</p>
          <p :if={card.phase in [:failed, :ready_partial]} role="alert" class="mt-4 whitespace-pre-wrap break-words text-sm text-red-300">Checks failed: {card.error || "Medallion data is incomplete. Retry the import from Logs."}</p>
          <p :if={card.phase in [:in_progress, :importing, :projecting, :building_gold, :checking]} class="mt-4 text-sm text-zinc-400">{progress_label(card.phase)}</p>
          <div class="mt-4 flex flex-wrap gap-5 text-xs">
            <.link :if={card.source_key} navigate={~p"/encounters/#{card.source_key}"} class="text-wow-gold hover:underline">Review pull →</.link>
            <.link :if={card.public_id && @file.last_parsed_at} id={"ask-why-#{card.key}"} navigate={AnalysisEntry.picker(%{log: @file.id, scope: "pull:#{card.public_id}"}, ~p"/tonight?#{%{log: @file.id}}")} class="text-blue-400 hover:text-blue-300">Ask why</.link>
          </div>
        </article>
      </section>
    </div>
    """
  end

  defp percent(value), do: :erlang.float_to_binary(value * 1.0, decimals: 1) <> "%"

  defp spell_name(blow), do: blow.spell_name || "Spell #{blow.spell_id}"

  defp clock(ms),
    do:
      "#{div(ms, 60_000)}:#{ms |> div(1000) |> rem(60) |> Integer.to_string() |> String.pad_leading(2, "0")}"

  defp phase_label(:ready), do: "Checked"
  defp phase_label(:ready_partial), do: "Partial checks"
  defp phase_label(:failed), do: "Error"
  defp phase_label(:stale), do: "Stale"
  defp phase_label(:in_progress), do: "In progress"
  defp phase_label(_), do: "Checking"
  defp progress_label(:in_progress), do: "Pull in progress. Waiting for the combat log to flush."

  defp progress_label(_),
    do: "Importing and checking this pull. Results appear when checks finish."
end
