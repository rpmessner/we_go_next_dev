defmodule WeGoNextWeb.EncounterLive.Show do
  @moduledoc """
  Encounter detail shell keyed by imported pull id.

  This route intentionally reads only imported observation and tracked failure
  read models. It must not call legacy analyzers, analyzer cache output, or
  `public.mechanic_criteria`.
  """

  use WeGoNextWeb, :live_view

  alias WeGoNext.{Accounts, Documents}
  alias WeGoNext.WowClass
  alias WeGoNextWeb.EncounterLive.DetailState
  alias WeGoNextWeb.AnalysisEntry
  alias WeGoNextWeb.AnalysisLive.{DockComponent, DockState}

  import WeGoNextWeb.EncounterComponents,
    only: [
      death_window_table: 1,
      survival_strip: 1,
      format_duration: 1,
      format_killing_blow: 1,
      format_number: 1,
      wowhead_link: 1
    ]

  @impl true
  def mount(%{"source_encounter_key" => source_encounter_key} = params, _session, socket) do
    user = Accounts.get_or_create_default_user()

    socket =
      socket
      |> assign(:source_encounter_key, source_encounter_key)
      |> assign(:detail_status, :missing)
      |> assign(dock_state: :closed, dock: DockState.initial(), dock_subscribed: MapSet.new())
      |> assign(:detail_state, DetailState.initial())
      |> transition({:params, Map.get(params, "tab")})

    case Documents.fetch_encounter(source_encounter_key) do
      {:ok, document} ->
        {:ok,
         socket
         |> assign(:page_title, document.encounter.name)
         |> assign(:user, user)
         |> assign(:document, document)
         |> transition({:document, document})
         |> assign(:encounter, document.encounter)
         |> assign(:counts, document.counts)
         |> assign(:roster, document.roster)
         |> assign(:deaths, document.deaths)
         |> assign(:survival_usage, Map.get(document, :survival_usage) || empty_survival_usage())
         |> assign(:pull_review, normalize_pull_review(document))
         |> assign(:failure_preview, normalize_failure_preview(document.failure_preview))
         |> assign(:interrupt_coverage, document.interrupt_coverage)
         |> assign(:observed_mechanics, normalize_observed_mechanics(document.observed_mechanics))
         |> assign(:personal_pull_summary, document.personal_pull_summary)}

      {:error, reason} ->
        {:ok,
         socket
         |> assign(:page_title, "Encounter Not Found")
         |> assign(:user, user)
         |> assign(:document, nil)
         |> transition({:document, nil})
         |> assign(:encounter, nil)
         |> assign(:counts, %{})
         |> assign(:roster, [])
         |> assign(:deaths, [])
         |> assign(:survival_usage, empty_survival_usage())
         |> assign(:pull_review, %{
           damage_done: [],
           low_dps: [],
           damage_taken_spells: [],
           debuffs: %{boss: [], player: [], all: []}
         })
         |> assign(:failure_preview, %{mechanics: [], diagnostics: [], counts: %{failures: 0}})
         |> assign(:interrupt_coverage, %{spell_coverage: [], player_contributions: []})
         |> assign(:observed_mechanics, %{mechanics: [], counts: %{observed_spells: 0}})
         |> assign(:personal_pull_summary, %{selected_player_guid: nil, players: []})
         |> assign(:error, not_found_message(reason, source_encounter_key))}
    end
  end

  @impl true
  def handle_params(params, uri, socket) do
    uri = URI.parse(uri)
    origin = uri.path <> if(uri.query, do: "?" <> uri.query, else: "")
    entry_pull = AnalysisEntry.pull(socket.assigns.source_encounter_key, socket.assigns.user.id)

    answer =
      with {:ok, id} <- Ecto.UUID.cast(params["answer"]),
           %{scope: scope} = question <- WeGoNext.Analysis.get_question(id),
           true <- to_string(scope["log"]) == params["log"] do
        question
      else
        _ -> nil
      end

    {:noreply,
     socket
     |> assign(
       analysis_answer: answer,
       analysis_origin: origin,
       entry_pull: entry_pull,
       dock_selection: params["analysis"]
     )
     |> transition({:params, Map.get(params, "tab")})
     |> load_dock()}
  end

  @impl true
  def handle_info({:analysis_question, id, {:text_delta, text}}, socket) do
    {:ok, state, dock, _} =
      DockState.step(socket.assigns.dock_state, :delta, %{socket.assigns.dock | input: {id, text}})

    {:noreply, assign(socket, dock_state: state, dock: dock)}
  end

  def handle_info({:analysis_question, _id, _event}, socket), do: {:noreply, load_dock(socket)}

  defp load_dock(socket) do
    entry = socket.assigns.entry_pull

    questions =
      if entry,
        do:
          WeGoNext.Analysis.Page.questions(entry.log)
          |> Enum.filter(&(&1.scope == entry.scope.scope)),
        else: []

    selected = Enum.find(questions, &(&1.id == socket.assigns.dock_selection))
    open = not is_nil(entry) and not is_nil(socket.assigns.dock_selection)
    ids = MapSet.new(if(open, do: questions, else: []), & &1.id)

    if connected?(socket) do
      for id <- MapSet.difference(ids, socket.assigns.dock_subscribed),
          do: WeGoNext.Analysis.subscribe_question(id)

      for id <- MapSet.difference(socket.assigns.dock_subscribed, ids),
          do:
            Phoenix.PubSub.unsubscribe(
              WeGoNext.PubSub,
              WeGoNext.Analysis.QuestionRunner.topic(id)
            )
    end

    {:ok, state, dock, _} =
      DockState.step(socket.assigns.dock_state, :snapshot, %{
        socket.assigns.dock
        | input: %{open: open, question: selected}
      })

    assign(socket, dock_state: state, dock: dock, dock_questions: questions, dock_subscribed: ids)
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, transition(socket, {:switch_tab, tab})}
  end

  @impl true
  def handle_event("select_personal_player", params, socket) do
    player_guid = get_in(params, ["personal", "player_guid"]) || Map.get(params, "player_guid")

    {:noreply, transition(socket, {:select_personal_player, player_guid})}
  end

  @impl true
  def handle_event("toggle_untagged_mechanics", _params, socket) do
    {:noreply, transition(socket, :toggle_untagged_mechanics)}
  end

  @impl true
  def handle_event("toggle_death_heals", %{"key" => key}, socket) do
    {:noreply, transition(socket, {:toggle_death_heals, key})}
  end

  def handle_event("toggle_player_debuffs", _params, socket) do
    {:noreply, transition(socket, :toggle_player_debuffs)}
  end

  @impl true
  def render(%{encounter: nil} = assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <.back navigate={~p"/"}>Back to encounters</.back>
        <.link navigate={~p"/failures"} class="text-sm text-zinc-400 hover:text-zinc-200">
          View failures
        </.link>
      </div>

      <section class="rounded-lg border border-zinc-700 bg-zinc-800 p-6">
        <h1 class="text-2xl font-bold text-wow-gold">Encounter Not Found</h1>
        <p class="mt-2 text-sm text-zinc-400">{@error}</p>
      </section>
    </div>
    """
  end

  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
        <div>
          <.back navigate={~p"/"}>Back to encounters</.back>
          <h1 class="mt-3 text-2xl font-bold text-wow-gold">{@encounter.name}</h1>
          <p class="mt-1 text-sm text-zinc-400">
            Encounter document {@document.source_encounter_key} &middot; Started {format_datetime(@encounter.start_time)}
          </p>
        </div>

        <.link navigate={~p"/failures"} class="text-sm text-zinc-400 hover:text-zinc-200">
          View failures
        </.link>
      </div>

      <div :if={@entry_pull} class="flex flex-wrap gap-5 text-sm">
        <.link id="ask-about-pull" navigate={AnalysisEntry.picker(%{log: @entry_pull.log.id, scope: @entry_pull.scope.key}, @analysis_origin)} class="text-blue-400 hover:text-blue-300">Ask about this pull</.link>
        <.link :if={@dock_state == :closed} id="show-analysis-dock" patch={dock_path(assigns, "open")} class="text-zinc-400 hover:text-zinc-200">Show analysis panel</.link>
      </div>

      <div class={["grid items-start gap-6", @dock_state != :closed && "xl:grid-cols-[minmax(0,1fr)_22rem]"]}>
      <div class="min-w-0 space-y-6">
      <.document_state_banner state={@document_state} document={@document} />

      <section class="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
        <.pull_stat
          label="Deaths"
          value={to_string(@counts.deaths || 0)}
          tone={if @counts.deaths > 0, do: :danger, else: :ok}
        />
        <.pull_stat
          label="Failures"
          value={to_string(@failure_preview.counts.failures || 0)}
          tone={if @failure_preview.counts.failures > 0, do: :danger, else: :ok}
        />
        <.pull_stat
          label="Missed Kicks"
          value={to_string(missed_interrupt_count(@interrupt_coverage))}
          tone={if missed_interrupt_count(@interrupt_coverage) > 0, do: :warning, else: :ok}
        />
        <.pull_stat
          label="Damage Done"
          value={format_number(total_damage_done(@pull_review.damage_done))}
          tone={:neutral}
        />
        <.pull_stat
          label="Low Damage"
          value={to_string(length(@pull_review.low_dps))}
          tone={if @pull_review.low_dps == [], do: :ok, else: :warning}
        />
      </section>

      <nav class="border-b border-zinc-700">
        <div class={if @dock_state == :closed, do: "flex gap-5 overflow-x-auto", else: "flex flex-wrap gap-x-5 gap-y-2"}>
          <.tab_button tab={:overview} active={@active_tab}>Overview</.tab_button>
          <.tab_button tab={:mechanics} active={@active_tab} count={@observed_mechanics.counts.observed_spells}>
            Mechanics
          </.tab_button>
          <.tab_button tab={:damage} active={@active_tab} count={length(@pull_review.low_dps)}>
            Damage
          </.tab_button>
          <.tab_button tab={:failures} active={@active_tab} count={@failure_preview.counts.failures}>
            Failures
          </.tab_button>
          <.tab_button tab={:deaths} active={@active_tab} count={@counts.deaths}>Death Recap</.tab_button>
          <.tab_button tab={:interrupts} active={@active_tab} count={@counts.interrupt_opportunities}>
            Interrupt Coverage
          </.tab_button>
          <.tab_button tab={:personal} active={@active_tab}>Personal Pulls</.tab_button>
        </div>
      </nav>

      <div :if={@active_tab == :overview} class="space-y-6">
        <section class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
          <div class="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <.metadata_item label="Difficulty" value={@encounter.difficulty_name || "Unknown"} />
            <.metadata_item label="Result" value={if @encounter.success, do: "Kill", else: "Wipe"} />
            <.metadata_item label="Duration" value={format_duration(@encounter)} />
            <.metadata_item label="Group Size" value={format_value(@encounter.group_size)} />
            <.metadata_item label="WoW Encounter ID" value={@encounter.wow_encounter_id} />
            <.metadata_item label="Instance ID" value={format_value(@encounter.instance_id)} />
            <.metadata_item label="Started" value={format_datetime(@encounter.start_time)} />
            <.metadata_item label="Source Key" value={@document.source_encounter_key} />
          </div>
        </section>

        <section class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
          <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Pull Signals</h2>
          <div class="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <.signal_item
              label="Deaths"
              value={to_string(@counts.deaths || 0)}
              detail={pluralize_label(@counts.deaths || 0, "player death")}
              tone={if @counts.deaths > 0, do: :danger, else: :ok}
            />
            <.signal_item
              label="Tracked Failures"
              value={to_string(@failure_preview.counts.failures || 0)}
              detail={pluralize_label(@failure_preview.counts.players || 0, "player")}
              tone={if @failure_preview.counts.failures > 0, do: :danger, else: :ok}
            />
            <.signal_item
              label="Failure Damage"
              value={format_number(@failure_preview.counts.damage || 0)}
              detail={pluralize_label(@failure_preview.counts.mechanics || 0, "tracked mechanic")}
              tone={if (@failure_preview.counts.damage || 0) > 0, do: :danger, else: :ok}
            />
            <.signal_item
              label="Missed Kicks"
              value={to_string(missed_interrupt_count(@interrupt_coverage))}
              detail={pluralize_label(length(@interrupt_coverage.spell_coverage), "watched spell")}
              tone={if missed_interrupt_count(@interrupt_coverage) > 0, do: :warning, else: :ok}
            />
            <.signal_item
              label="Low Damage"
              value={to_string(length(@pull_review.low_dps))}
              detail="survivors below pace"
              tone={if @pull_review.low_dps == [], do: :ok, else: :warning}
            />
            <.signal_item
              label="Top Damage Taken"
              value={top_damage_taken_value(@pull_review.damage_taken_spells)}
              detail={top_damage_taken_label(@pull_review.damage_taken_spells)}
              tone={if @pull_review.damage_taken_spells == [], do: :ok, else: :neutral}
            />
            <.signal_item
              label="Encounter Debuffs"
              value={to_string(length(@pull_review.debuffs.boss))}
              detail={pluralize_label(total_debuff_applications(@pull_review.debuffs.boss), "application")}
              tone={if @pull_review.debuffs.boss == [], do: :ok, else: :neutral}
            />
            <.signal_item
              label="Roster"
              value={to_string(@counts.players || 0)}
              detail={format_roster_detail(@encounter.group_size)}
              tone={:neutral}
            />
          </div>
        </section>

        <section class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="border-b border-zinc-700 px-4 py-3">
            <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Roster</h2>
          </div>

          <div :if={@roster == []} class="px-4 py-6 text-sm text-zinc-400">
            No player roster data exists for this pull yet.
          </div>

          <div :if={@roster != []} class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Player</th>
                  <th class="px-4 py-2">Role</th>
                  <th class="px-4 py-2">Class</th>
                  <th class="px-4 py-2">Spec</th>
                  <th class="px-4 py-2 text-right">Item Level</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={player <- @roster} class="border-b border-zinc-700/60 last:border-0">
                  <td class="px-4 py-3">
                    <div class="font-medium" style={player_class_style(player.class_id)}>
                      {player.player_name}
                    </div>
                    <div class="text-xs font-mono text-zinc-500">{player.player_guid}</div>
                  </td>
                  <td class="px-4 py-3 text-sm text-zinc-300">
                    {format_role(player.detected_role, player.spec_id)}
                  </td>
                  <td class="px-4 py-3 text-sm text-zinc-300">{format_class(player.class_id)}</td>
                  <td class="px-4 py-3 text-sm text-zinc-300">{format_spec(player.spec_id)}</td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {format_value(player.item_level)}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </section>
      </div>

      <section :if={@active_tab == :damage} class="space-y-6">
        <div class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
          <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
            <div>
              <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
                Damage
              </h2>
              <p class="mt-2 text-sm text-zinc-400">
                Damage done ranking and low damage warnings for players who stayed alive long enough to evaluate.
              </p>
            </div>
            <div class="grid grid-cols-3 gap-2 text-right text-xs text-zinc-500">
              <div>
                <div class="font-mono text-base text-zinc-100">
                  {format_number(total_damage_done(@pull_review.damage_done))}
                </div>
                <div>damage</div>
              </div>
              <div>
                <div class="font-mono text-base text-zinc-100">
                  {length(@pull_review.damage_done)}
                </div>
                <div>players</div>
              </div>
              <div>
                <div class="font-mono text-base text-zinc-100">
                  {length(@pull_review.low_dps)}
                </div>
                <div>warnings</div>
              </div>
            </div>
          </div>
        </div>

        <section class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="border-b border-zinc-700 px-4 py-3">
            <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
              Low Damage Warnings
            </h3>
          </div>

          <div :if={@pull_review.low_dps == []} class="px-4 py-6 text-sm text-zinc-400">
            No low damage warnings for this pull.
          </div>

          <div :if={@pull_review.low_dps != []} class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Player</th>
                  <th class="px-4 py-2">Role</th>
                  <th class="px-4 py-2 text-right">DPS</th>
                  <th class="px-4 py-2 text-right">Median Share</th>
                  <th class="px-4 py-2 text-right">Status</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={player <- @pull_review.low_dps} class="border-b border-zinc-700/60 last:border-0">
                  <td class="px-4 py-3">
                    <div class="font-medium" style={player_class_style(player.class_id)}>
                      {player.player_name || player.player_guid}
                    </div>
                  </td>
                  <td class="px-4 py-3 text-sm text-zinc-300">
                    {format_role(player.detected_role, player.spec_id)}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {format_number(player.dps)}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-yellow-200">
                    {player.percent_of_median}%
                  </td>
                  <td class="px-4 py-3 text-right text-sm text-zinc-300">
                    {damage_done_status(player)}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </section>

        <section class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="border-b border-zinc-700 px-4 py-3">
            <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
              Damage Done Ranking
            </h3>
          </div>

          <div :if={@pull_review.damage_done == []} class="px-4 py-6 text-sm text-zinc-400">
            No damage meter rows exist for this pull.
          </div>

          <div :if={@pull_review.damage_done != []} class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Player</th>
                  <th class="px-4 py-2">Role</th>
                  <th class="px-4 py-2 text-right">DPS</th>
                  <th class="px-4 py-2 text-right">Total</th>
                  <th class="px-4 py-2 text-right">Status</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={player <- @pull_review.damage_done} class="border-b border-zinc-700/60 last:border-0">
                  <td class="px-4 py-3">
                    <div class="font-medium" style={player_class_style(player.class_id)}>
                      {player.player_name || player.player_guid}
                    </div>
                  </td>
                  <td class="px-4 py-3 text-sm text-zinc-300">
                    {format_role(player.detected_role, player.spec_id)}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {format_number(player.dps)}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {format_number(player.total_damage)}
                  </td>
                  <td class="px-4 py-3 text-right text-sm text-zinc-300">
                    {damage_done_status(player)}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </section>
      </section>

      <section :if={@active_tab == :mechanics} class="space-y-6">
        <div class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
          <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
            <div>
              <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
                Pull Review
              </h2>
              <p class="mt-2 text-sm text-zinc-400">
                Fast between-pull view of failures, debuffs, and encounter spells.
              </p>
            </div>
            <div class="grid grid-cols-3 gap-2 text-right text-xs text-zinc-500">
              <div>
                <div class="font-mono text-base text-zinc-100">
                  {tagged_mechanic_count(@observed_mechanics.mechanics)}
                </div>
                <div>tagged</div>
              </div>
              <div>
                <div class="font-mono text-base text-zinc-100">
                  {untagged_mechanic_count(@observed_mechanics.mechanics)}
                </div>
                <div>untagged</div>
              </div>
              <div>
                <div class="font-mono text-base text-zinc-100">
                  {@failure_preview.counts.failures || 0}
                </div>
                <div>failures</div>
              </div>
            </div>
          </div>
        </div>

        <section class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="border-b border-zinc-700 px-4 py-3">
            <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
              Damage Taken
            </h3>
          </div>

          <div :if={@pull_review.damage_taken_spells == []} class="px-4 py-6 text-sm text-zinc-400">
            No damage taken rows exist for this pull.
          </div>

          <div :if={@pull_review.damage_taken_spells != []} class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Ability</th>
                  <th class="px-4 py-2">Category</th>
                  <th class="px-4 py-2 text-right">Damage</th>
                  <th class="px-4 py-2 text-right">Hits</th>
                  <th class="px-4 py-2 text-right">Players</th>
                  <th class="px-4 py-2 text-right">Max Hit</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={spell <- @pull_review.damage_taken_spells} id={"damage-spell-#{spell.spell_id}"} class={["border-b border-zinc-700/60 last:border-0", if(suppressed?(spell), do: "text-zinc-400", else: "text-zinc-300")]}>
                  <td class="px-4 py-3">
                    <div class={["font-medium", !suppressed?(spell) && "text-zinc-100"]}>
                      <.wowhead_link spell_id={spell.spell_id} name={spell.spell_name} />
                    </div>
                    <div class="whitespace-nowrap text-xs text-zinc-500">Spell {spell.spell_id}</div>
                  </td>
                  <td class="px-4 py-3">
                    <span class={["inline-block whitespace-nowrap", damage_tag_class(spell)]}>
                      {damage_tag_label(spell)}
                    </span>
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm">
                    {format_number(spell.total_damage)}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm">{spell.hits}</td>
                  <td class="px-4 py-3 text-right font-mono text-sm">
                    {spell.players_hit}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm">
                    {format_number(spell.max_hit)}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </section>

        <section class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="flex flex-col gap-3 border-b border-zinc-700 px-4 py-3 sm:flex-row sm:items-center sm:justify-between">
            <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
              Debuffs
            </h3>
            <label class="flex items-center gap-2 text-sm text-zinc-400">
              <input
                type="checkbox"
                checked={@show_player_debuffs}
                phx-click="toggle_player_debuffs"
                class="rounded border-zinc-600 bg-zinc-700 text-wow-gold focus:ring-wow-gold focus:ring-offset-zinc-900"
              />
              Show player-applied debuffs
            </label>
          </div>

          <div :if={visible_debuffs(@pull_review.debuffs, @show_player_debuffs) == []} class="px-4 py-6 text-sm text-zinc-400">
            No debuffs match the current filter.
          </div>

          <div :if={visible_debuffs(@pull_review.debuffs, @show_player_debuffs) != []} class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Debuff</th>
                  <th class="px-4 py-2">Source</th>
                  <th class="px-4 py-2 text-right">Applications</th>
                  <th class="px-4 py-2 text-right">Players</th>
                  <th class="px-4 py-2 text-right">Max Stacks</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={debuff <- visible_debuffs(@pull_review.debuffs, @show_player_debuffs)} class="border-b border-zinc-700/60 last:border-0">
                  <td class="px-4 py-3">
                    <div class="font-medium text-zinc-100">
                      <.wowhead_link spell_id={debuff.spell_id} name={debuff.spell_name} />
                    </div>
                    <div class="text-xs text-zinc-500">Spell {debuff.spell_id}</div>
                  </td>
                  <td class="px-4 py-3 text-sm text-zinc-300">{format_debuff_source(debuff)}</td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {debuff.applications}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {debuff.players_hit}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {debuff.max_stack_count}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </section>

        <section class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="flex flex-col gap-3 border-b border-zinc-700 px-4 py-3 sm:flex-row sm:items-center sm:justify-between">
            <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
              Encounter Spells
            </h3>
            <label class="flex items-center gap-2 text-sm text-zinc-400">
              <input
                type="checkbox"
                checked={@show_untagged_mechanics}
                phx-click="toggle_untagged_mechanics"
                class="rounded border-zinc-600 bg-zinc-700 text-wow-gold focus:ring-wow-gold focus:ring-offset-zinc-900"
              />
              Show untagged/noise
            </label>
          </div>

          <div :if={visible_mechanics(@observed_mechanics.mechanics, @show_untagged_mechanics) == []} class="px-4 py-6 text-sm text-zinc-400">
            No encounter spells match the current filter.
          </div>

          <div :if={visible_mechanics(@observed_mechanics.mechanics, @show_untagged_mechanics) != []} class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Spell</th>
                  <th class="px-4 py-2">Category</th>
                  <th class="px-4 py-2 text-right">Damage</th>
                  <th class="px-4 py-2 text-right">Events</th>
                  <th class="px-4 py-2 text-right">Players</th>
                  <th class="px-4 py-2">Seen As</th>
                </tr>
              </thead>
              <tbody>
                <tr
                  :for={mechanic <- visible_mechanics(@observed_mechanics.mechanics, @show_untagged_mechanics)}
                  class="border-b border-zinc-700/60 last:border-0"
                >
                  <td class="px-4 py-3">
                    <div class="font-medium text-zinc-100">
                      <.wowhead_link spell_id={mechanic.spell_id} name={mechanic.spell_name} />
                    </div>
                    <div class="text-xs text-zinc-500">
                      Spell {mechanic.spell_id}
                      <span :if={mechanic.boss_name}>&bull; {mechanic.boss_name}</span>
                    </div>
                    <div :if={Map.get(mechanic.observed, :top_players, []) != []} id={"top-players-#{mechanic.spell_id}"} class="mt-2 text-xs text-zinc-400">
                      <div class="font-medium text-zinc-300">Top affected players</div>
                      <div :for={player <- mechanic.observed.top_players} class="whitespace-nowrap">
                        {player.player_name} · {impact_label(player)}
                      </div>
                    </div>
                  </td>
                  <td class="px-4 py-3">
                    <span class={mechanic_tag_class(mechanic)}>
                      {mechanic_tag_label(mechanic)}
                    </span>
                    <div :if={mechanic.facts.failure_count > 0} class="mt-1 text-xs text-red-300">
                      {mechanic.facts.failure_count} failure{plural(mechanic.facts.failure_count)}
                    </div>
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {format_number(mechanic.observed.total_damage)}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {mechanic_event_count(mechanic)}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {mechanic_player_count(mechanic)}
                  </td>
                  <td class="px-4 py-3 text-sm text-zinc-300">
                    {format_observed_channels(mechanic)}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </section>

        <section :if={Map.get(@observed_mechanics, :missing_evidence, []) != []} id="missing-evidence" class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="px-4 py-3">
            <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Missing evidence</h3>
            <p class="text-sm text-zinc-400">These spells are expected for this boss but have no matching observations in this pull. This does not indicate a failure.</p>
          </div>
          <div :for={spell <- @observed_mechanics.missing_evidence} class="flex flex-wrap items-center gap-2 border-t border-zinc-700/60 px-4 py-2 text-sm text-zinc-300">
            <.wowhead_link spell_id={spell.spell_id} name={spell.spell_name} />
            <span class="text-xs text-zinc-400">Spell {spell.spell_id}</span>
            <span class={untagged_tag_class()}>{format_mechanic_type(spell.evidence_family)}</span>
          </div>
        </section>
      </section>

      <section :if={@active_tab == :failures} class="space-y-6">
        <div class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
          <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
            Failures
          </h2>
          <div class="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <.count_item label="Mechanics" value={@failure_preview.counts.mechanics || 0} />
            <.count_item label="Players" value={@failure_preview.counts.players || 0} />
            <.count_item label="Failures" value={@failure_preview.counts.failures || 0} />
            <.count_item label="Damage" value={@failure_preview.counts.damage || 0} />
          </div>
        </div>

        <div :if={@failure_preview.diagnostics != []} class="space-y-2">
          <div
            :for={diagnostic <- @failure_preview.diagnostics}
            class={failure_preview_diagnostic_class(diagnostic.severity)}
          >
            <div class="font-medium text-zinc-100">{diagnostic.title}</div>
            <p class="mt-1 text-sm text-zinc-300">{diagnostic.body}</p>
          </div>
        </div>

        <div :if={@failure_preview.mechanics == [] and @failure_preview.diagnostics == []} class="rounded-lg border border-zinc-700 bg-zinc-800 px-4 py-6 text-sm text-zinc-400">
          No mechanic failures exist for this pull.
        </div>

        <section
          :for={mechanic <- @failure_preview.mechanics}
          class="rounded-lg border border-zinc-700 bg-zinc-800"
        >
          <div class="flex flex-col gap-2 border-b border-zinc-700 px-4 py-3 sm:flex-row sm:items-start sm:justify-between">
            <div>
              <h3 class="font-semibold text-zinc-100">
                <.wowhead_link spell_id={mechanic.spell_id} name={mechanic.spell_name} />
              </h3>
              <p class="mt-1 text-xs text-zinc-500">
                Spell {mechanic.spell_id}
                <span :if={mechanic.boss_name}> &bull; {mechanic.boss_name}</span>
                <span> &bull; {format_mechanic_type(mechanic.mechanic_type)}</span>
              </p>
            </div>
            <div class="text-sm text-zinc-400 sm:text-right">
              <span class="font-semibold text-zinc-100">{mechanic.failure_count}</span>
              failure{plural(mechanic.failure_count)}
              <span class="text-zinc-600">&bull;</span>
              {format_number(mechanic.total_damage)} damage
            </div>
          </div>

          <div class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Player</th>
                  <th class="px-4 py-2">Role</th>
                  <th class="px-4 py-2 text-right">Failures</th>
                  <th class="px-4 py-2 text-right">Damage</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={player <- mechanic.players} class="border-b border-zinc-700/60 last:border-0">
                  <td class="px-4 py-3">
                    <div class="font-medium" style={player_class_style(player.class_id)}>
                      {player.player_name || player.player_guid}
                    </div>
                    <div class="text-xs font-mono text-zinc-500">{player.player_guid}</div>
                  </td>
                  <td class="px-4 py-3 text-sm text-zinc-300">
                    {format_role(player.detected_role, player.spec_id)}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {player.failure_count}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {format_number(player.total_damage)}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>

          <div
            :if={Map.get(mechanic, :targeted_cone_events, []) != []}
            class="border-t border-zinc-700 px-4 py-3"
          >
            <div class="text-xs font-semibold uppercase tracking-wide text-zinc-500">
              Cone Events
            </div>
            <div class="mt-3 space-y-3">
              <div
                :for={event <- mechanic.targeted_cone_events}
                class="rounded border border-zinc-700/80 bg-zinc-900/40 p-3"
              >
                <div class="flex flex-col gap-2 sm:flex-row sm:items-start sm:justify-between">
                  <div>
                    <div class="text-sm text-zinc-300">
                      Target:
                      <span class="font-medium text-zinc-100">
                        {event.target_name || event.target_guid}
                      </span>
                    </div>
                    <div class="mt-1 text-xs font-mono text-zinc-500">{event.target_guid}</div>
                  </div>
                  <div class="text-sm text-zinc-400 sm:text-right">
                    <span class="font-semibold text-zinc-100">{event.hit_count}</span>
                    hit
                    <span class="text-zinc-600">&bull;</span>
                    <span class="font-semibold text-zinc-100">{event.collateral_count}</span>
                    collateral
                    <span class="text-zinc-600">&bull;</span>
                    {format_confidence(event.confidence)}
                  </div>
                </div>

                <div class="mt-3 flex flex-wrap gap-2">
                  <span
                    :for={hit <- event.hit_players}
                    class="rounded border border-zinc-700 bg-zinc-800 px-2 py-1 text-xs text-zinc-300"
                  >
                    {field(hit, :player_name) || field(hit, :player_guid)}
                    <span class="text-zinc-500">
                      {format_role(field(hit, :detected_role), nil)}
                    </span>
                    <span :if={(field(hit, :total_damage) || 0) > 0} class="font-mono text-zinc-400">
                      {format_number(field(hit, :total_damage))}
                    </span>
                  </span>
                </div>
              </div>
            </div>
          </div>
        </section>
      </section>

      <div :if={@analysis_answer} id="back-to-answer" class="sticky top-0 z-20 mb-4 rounded-lg border border-blue-800 bg-zinc-900 p-3 text-sm">
        <.link navigate={~p"/analysis?#{%{log: @analysis_answer.scope["log"], question: @analysis_answer.id}}"} class="text-blue-400">← Back to the answer</.link>
        <p title={@analysis_answer.text} class="mt-1 line-clamp-1 break-words text-zinc-400">{@analysis_answer.text}</p>
      </div>
      <section :if={@active_tab == :deaths} class="rounded-lg border border-zinc-700 bg-zinc-800">
        <div class="border-b border-zinc-700 px-4 py-3">
          <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Death Recap</h2>
          <p :if={survival_rollup_line(@survival_usage, :players_with_no_usage, @roster)} class="mt-1 text-xs text-zinc-400">
            No survival actions this pull:
            <span class="text-zinc-300">{survival_rollup_line(@survival_usage, :players_with_no_usage, @roster)}</span>
          </p>
          <p :if={survival_rollup_line(@survival_usage, :players_with_no_rock_or_pot, @roster)} class="mt-1 text-xs text-zinc-400">
            Never rocked or potted:
            <span class="text-zinc-300">{survival_rollup_line(@survival_usage, :players_with_no_rock_or_pot, @roster)}</span>
          </p>
        </div>

        <div :if={@deaths == []} class="px-4 py-6 text-sm text-zinc-400">
          No death recap data exists for this pull.
        </div>

        <div :if={@deaths != []} class="divide-y divide-zinc-700">
          <article :for={death <- @deaths} id={"death-#{death.target_guid}-#{death.died_at_ms_into_fight}"} class="scroll-mt-20 p-4 target:bg-blue-950/30">
            <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
              <div>
                <div class="flex flex-wrap items-center gap-x-3 gap-y-1">
                  <span class="font-mono text-sm font-semibold text-wow-death">
                    {format_ms(death.died_at_ms_into_fight)}
                  </span>
                  <span class="font-semibold" style={player_class_style(death.class_id)}>
                    {death.player_name || death.target_guid}
                  </span>
                  <span class="text-xs uppercase tracking-wide text-zinc-500">
                    {format_role(death.detected_role, death.spec_id)}
                  </span>
                </div>
                <p class="mt-1 text-xs font-mono text-zinc-500">{death.target_guid}</p>
              </div>

              <div class="text-sm text-zinc-300 sm:text-right">
                <div class="font-medium text-zinc-100">{format_killing_blow(death)}</div>
                <div class="mt-1 text-xs text-zinc-500">
                  Source {format_value(death.killing_blow_source_guid)}
                </div>
              </div>
            </div>

            <.survival_strip death={death} />

            <.death_window_table death={death} heal_keys={@death_heal_keys} />
          </article>
        </div>
      </section>

      <section :if={@active_tab == :interrupts} class="space-y-6">
        <div class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
          <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Interrupt Coverage</h2>
          <p class="mt-2 text-sm text-zinc-400">
            {Map.get(@interrupt_coverage, :explanation, "Legacy cast counts may include non-actionable completions. Reimport the log to verify misses.")}
          </p>
          <p :if={(get_in(@interrupt_coverage, [:outcomes, :non_actionable]) || 0) > 0} id="excluded-interrupts" class="mt-2 text-sm text-zinc-400">
            Non-actionable completions excluded: {@interrupt_coverage.outcomes.non_actionable}
          </p>
        </div>

        <div class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="border-b border-zinc-700 px-4 py-3">
            <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Spell Coverage</h3>
          </div>

          <div :if={@interrupt_coverage.spell_coverage == []} class="px-4 py-6 text-sm text-zinc-400">
            No interrupt opportunities exist for this pull.
          </div>

          <div :if={@interrupt_coverage.spell_coverage != []} class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Spell</th>
                  <th class="px-4 py-2 text-right">Opportunities</th>
                  <th class="px-4 py-2 text-right">Interrupted</th>
                  <th class="px-4 py-2 text-right">{if Map.has_key?(@interrupt_coverage, :outcomes), do: "Missed Kicks", else: "Cast Successes"}</th>
                  <th class="px-4 py-2 text-right">Targets</th>
                  <th class="px-4 py-2">Tracking</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={spell <- @interrupt_coverage.spell_coverage} class="border-b border-zinc-700/60 last:border-0">
                  <td class="px-4 py-3">
                    <div class="font-medium text-zinc-100">
                      <.wowhead_link spell_id={spell.spell_id} name={spell.spell_name} />
                    </div>
                    <div class="text-xs text-zinc-500">Spell {spell.spell_id}</div>
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {spell.total_opportunities}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {spell.successful_interrupts}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {spell.missed_casts}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {spell.target_count}
                  </td>
                  <td class="px-4 py-3 text-sm">
                    <span
                      :if={spell.required_failure_count}
                      class="rounded bg-red-950 px-2 py-1 text-xs font-medium text-red-300"
                    >
                      Required interrupt failures: {spell.required_failure_count}
                    </span>
                    <span :if={!spell.required_failure_count} class="text-zinc-500">Raw evidence</span>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>

        <div class="rounded-lg border border-zinc-700 bg-zinc-800">
          <div class="border-b border-zinc-700 px-4 py-3">
            <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Player Contributions</h3>
          </div>

          <div :if={@interrupt_coverage.player_contributions == []} class="px-4 py-6 text-sm text-zinc-400">
            No successful player interrupts are stored for this pull.
          </div>

          <div :if={@interrupt_coverage.player_contributions != []} class="overflow-x-auto">
            <table class="w-full">
              <thead>
                <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                  <th class="px-4 py-2">Player</th>
                  <th class="px-4 py-2 text-right">Interrupts</th>
                  <th class="px-4 py-2 text-right">Spells Covered</th>
                  <th class="px-4 py-2">Top Coverage</th>
                </tr>
              </thead>
              <tbody>
                <tr :for={player <- @interrupt_coverage.player_contributions} class="border-b border-zinc-700/60 last:border-0">
                  <td class="px-4 py-3">
                    <div class="font-medium" style={player_class_style(player.class_id)}>
                      {player.player_name || player.interrupter_guid}
                    </div>
                    <div class="text-xs font-mono text-zinc-500">{player.interrupter_guid}</div>
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {player.total_interrupts}
                  </td>
                  <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                    {player.interrupted_spell_count}
                  </td>
                  <td class="px-4 py-3 text-sm text-zinc-300">
                    {format_spell_counts(player.by_spell)}
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </section>

      <section :if={@active_tab == :personal} class="space-y-6">
        <div class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
          <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
            <div>
              <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Personal Pull Summary</h2>
              <p class="mt-2 text-sm text-zinc-400">
                Player-scoped damage, death, interrupt, and mechanic failure summary for this pull.
              </p>
            </div>

            <form
              :if={@personal_pull_summary.players != []}
              phx-change="select_personal_player"
              class="sm:min-w-64"
            >
              <label for="personal-player-guid" class="block text-xs font-medium uppercase tracking-wide text-zinc-500">
                Player
              </label>
              <select
                id="personal-player-guid"
                name="personal[player_guid]"
                class="mt-1 w-full rounded border border-zinc-700 bg-zinc-900 px-3 py-2 text-sm text-zinc-100"
              >
                <option
                  :for={player <- @personal_pull_summary.players}
                  value={player.player_guid}
                  selected={player.player_guid == @selected_personal_player_guid}
                >
                  {player.player_name}
                </option>
              </select>
            </form>
          </div>
        </div>

        <div :if={@selected_personal_player == nil} class="rounded-lg border border-zinc-700 bg-zinc-800 px-4 py-6 text-sm text-zinc-400">
          No player roster data exists for this pull.
        </div>

        <div :if={@selected_personal_player} class="space-y-6">
          <section class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
            <div class="flex flex-col gap-1 sm:flex-row sm:items-end sm:justify-between">
              <div>
                <h3 class="text-xl font-semibold" style={player_class_style(@selected_personal_player.class_id)}>
                  {@selected_personal_player.player_name}
                </h3>
                <p class="text-xs font-mono text-zinc-500">{@selected_personal_player.player_guid}</p>
              </div>
              <div class="text-sm text-zinc-400">
                {format_role(
                  @selected_personal_player.detected_role,
                  @selected_personal_player.spec_id
                )}
                <span class="text-zinc-600">&bull;</span>
                {format_class(@selected_personal_player.class_id)}
                <span class="text-zinc-600">&bull;</span>
                {format_spec(@selected_personal_player.spec_id)}
              </div>
            </div>
          </section>

          <section class="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <.metric_item label="Damage Done" value={format_number(@selected_personal_player.damage_done)} />
            <.metric_item label="Damage Taken" value={format_number(@selected_personal_player.damage_taken)} />
            <.metric_item label="Mechanic Failures" value={to_string(@selected_personal_player.mechanic_failures)} />
            <.metric_item label="Failure Damage" value={format_number(@selected_personal_player.failure_damage)} />
            <.metric_item label="Successful Interrupts" value={to_string(@selected_personal_player.successful_interrupts)} />
            <.metric_item label="Deaths" value={to_string(@selected_personal_player.death_count)} />
            <.metric_item label="First Death" value={format_optional_ms(@selected_personal_player.first_death_ms)} />
            <.metric_item label="Max Damage Taken" value={format_number(@selected_personal_player.max_damage_taken_hit)} />
          </section>

          <section class="rounded-lg border border-zinc-700 bg-zinc-800">
            <div class="border-b border-zinc-700 px-4 py-3">
              <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
                Defensive Coverage
              </h3>
            </div>

            <div class="border-b border-zinc-700 px-4 py-2 text-xs text-zinc-400">
              <span class="font-medium text-zinc-300">Used this pull:</span>
              {personal_usage_line(@survival_usage, @selected_personal_player.player_guid)}
              <span class="ml-2 text-zinc-600">
                Death-card availability is inferred from observed uses.
              </span>
            </div>

            <div :if={@selected_personal_player.defensive_analysis.summary.dangerous_events_count == 0} class="px-4 py-6 text-sm text-zinc-400">
              No failure damage or deaths exist for this player on this pull.
            </div>

            <div :if={@selected_personal_player.defensive_analysis.summary.dangerous_events_count > 0} class="space-y-4 p-4">
              <div class="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                <.metric_item
                  label="Defensive Windows"
                  value={to_string(@selected_personal_player.defensive_analysis.summary.windows_count)}
                />
                <.metric_item
                  label="Dangerous Events"
                  value={to_string(@selected_personal_player.defensive_analysis.summary.dangerous_events_count)}
                />
                <.metric_item
                  label="Covered"
                  value={to_string(@selected_personal_player.defensive_analysis.summary.covered_events_count)}
                />
                <.metric_item
                  label="Uncovered"
                  value={to_string(@selected_personal_player.defensive_analysis.summary.uncovered_events_count)}
                />
              </div>

              <div class="overflow-x-auto">
                <table class="w-full">
                  <thead>
                    <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                      <th class="px-4 py-2">Time</th>
                      <th class="px-4 py-2">Event</th>
                      <th class="px-4 py-2">Spell</th>
                      <th class="px-4 py-2 text-right">Amount</th>
                      <th class="px-4 py-2">Active Defensives</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr
                      :for={event <- @selected_personal_player.defensive_analysis.events}
                      class="border-b border-zinc-700/60 last:border-0"
                    >
                      <td class="px-4 py-3 font-mono text-sm text-zinc-300">
                        {format_ms(event.occurred_at_ms)}
                      </td>
                      <td class="px-4 py-3 text-sm text-zinc-300">
                        <span class={defensive_coverage_class(event.covered)}>
                          {defensive_coverage_label(event.covered)}
                        </span>
                        <div class="mt-1 text-xs text-zinc-500">
                          {format_dangerous_event_type(event.type)}
                        </div>
                      </td>
                      <td class="px-4 py-3 text-sm text-zinc-100">
                        {event.spell_name || event.mechanic_name || "Unknown"}
                      </td>
                      <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                        {format_number(event.amount)}
                      </td>
                      <td class="px-4 py-3 text-sm text-zinc-300">
                        {format_active_defensives(event.active_defensives)}
                      </td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </div>
          </section>

          <section class="rounded-lg border border-zinc-700 bg-zinc-800">
            <div class="border-b border-zinc-700 px-4 py-3">
              <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">
                Encounter Performance
              </h3>
            </div>

            <div :if={@selected_personal_player.performance.pulls == []} class="px-4 py-6 text-sm text-zinc-400">
              No same-boss participation rows exist for this player.
            </div>

            <div :if={@selected_personal_player.performance.pulls != []} class="space-y-4 p-4">
              <div class="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                <.metric_item
                  label="Recent Pulls"
                  value={to_string(@selected_personal_player.performance.summary.pull_count)}
                />
                <.metric_item
                  label="Avg Failures"
                  value={format_decimal(@selected_personal_player.performance.summary.avg_failures_per_pull)}
                />
                <.metric_item
                  label="Failure Delta"
                  value={format_delta(@selected_personal_player.performance.summary.current_failure_delta)}
                />
                <.metric_item
                  label="Damage Taken Delta"
                  value={format_number_delta(@selected_personal_player.performance.summary.current_damage_taken_delta)}
                />
              </div>

              <div class="overflow-x-auto">
                <table class="w-full">
                  <thead>
                    <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                      <th class="px-4 py-2">Pull</th>
                      <th class="px-4 py-2">Result</th>
                      <th class="px-4 py-2 text-right">Failures</th>
                      <th class="px-4 py-2 text-right">Deaths</th>
                      <th class="px-4 py-2 text-right">Damage Taken</th>
                      <th class="px-4 py-2 text-right">Interrupts</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr
                      :for={pull <- @selected_personal_player.performance.pulls}
                      class={[
                        "border-b border-zinc-700/60 last:border-0",
                        if(pull.current, do: "bg-zinc-900/50", else: nil)
                      ]}
                    >
                      <td class="px-4 py-3">
                        <div class="text-sm font-medium text-zinc-100">
                          {format_datetime(pull.start_time)}
                        </div>
                        <div :if={pull.current} class="text-xs text-wow-gold">Current pull</div>
                      </td>
                      <td class="px-4 py-3 text-sm text-zinc-300">{format_result(pull.success)}</td>
                      <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                        {pull.mechanic_failures}
                      </td>
                      <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                        {pull.death_count}
                      </td>
                      <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                        {format_number(pull.damage_taken)}
                      </td>
                      <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                        {pull.successful_interrupts}
                      </td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </div>
          </section>

          <section class="rounded-lg border border-zinc-700 bg-zinc-800">
            <div class="border-b border-zinc-700 px-4 py-3">
              <h3 class="text-sm font-semibold uppercase tracking-wide text-zinc-400">Raw Pull Totals</h3>
            </div>
            <div class="overflow-x-auto">
              <table class="w-full">
                <thead>
                  <tr class="border-b border-zinc-700 text-left text-xs uppercase tracking-wide text-zinc-500">
                    <th class="px-4 py-2">Category</th>
                    <th class="px-4 py-2 text-right">Amount</th>
                    <th class="px-4 py-2 text-right">Events</th>
                    <th class="px-4 py-2 text-right">Max Hit</th>
                  </tr>
                </thead>
                <tbody>
                  <tr class="border-b border-zinc-700/60">
                    <td class="px-4 py-3 text-sm text-zinc-100">Damage Done</td>
                    <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                      {format_number(@selected_personal_player.damage_done)}
                    </td>
                    <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                      {@selected_personal_player.damage_done_hits}
                    </td>
                    <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                      {format_number(@selected_personal_player.max_damage_done_hit)}
                    </td>
                  </tr>
                  <tr class="border-b border-zinc-700/60 last:border-0">
                    <td class="px-4 py-3 text-sm text-zinc-100">Damage Taken</td>
                    <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                      {format_number(@selected_personal_player.damage_taken)}
                    </td>
                    <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                      {@selected_personal_player.damage_taken_hits}
                    </td>
                    <td class="px-4 py-3 text-right font-mono text-sm text-zinc-300">
                      {format_number(@selected_personal_player.max_damage_taken_hit)}
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </section>
        </div>
      </section>
    </div>
    <DockComponent.panel :if={@dock_state != :closed} dock={@dock} state={@dock_state} questions={@dock_questions} entry={@entry_pull} path={fn id -> dock_path(assigns, id) end} picker={AnalysisEntry.picker(%{log: @entry_pull.log.id, scope: @entry_pull.scope.key}, dock_path(assigns, @dock_selection))} />
    </div>
    </div>
    """
  end

  defp dock_path(assigns, selection) do
    params = %{tab: assigns.active_tab}
    params = if selection, do: Map.put(params, :analysis, selection), else: params
    ~p"/encounters/#{assigns.source_encounter_key}?#{params}"
  end

  attr(:state, :any, required: true)
  attr(:document, :map, required: true)

  defp document_state_banner(%{state: :fresh} = assigns), do: ~H""

  defp document_state_banner(%{state: {:stale, current_version}} = assigns) do
    document = assigns.document
    schema = WeGoNext.Documents.EncounterDocument.schema_version()

    stale_data =
      document.derivation_version != current_version or
        not WeGoNext.Freshness.current?(document, [:silver_deaths, :failures, :wipe_cause])

    assigns =
      assign(assigns,
        current_version: current_version,
        stale_schema: Map.get(document, :schema_version) != schema,
        stale_data: stale_data
      )

    ~H"""
    <section class="rounded-lg border border-yellow-800/70 bg-yellow-950/30 p-4">
      <h2 class="text-sm font-semibold uppercase tracking-wide text-yellow-200">
        Stale Encounter Document
      </h2>
      <p :if={@stale_schema} class="mt-2 text-sm text-yellow-100">
        Rebuild the encounter document to see the latest mechanic and damage details.
      </p>
      <p :if={@stale_data} class="mt-2 text-sm text-yellow-100">
        This document was generated with derivation version
        <span class="font-mono">{@document.derivation_version || "unknown"}</span>
        (the app expects <span class="font-mono">{@current_version}</span>).
        Death projection version:
        <span class="font-mono">{Map.get(@document, :silver_death_derivation_version) || "unknown"}</span>
        (current: <span class="font-mono">{Documents.current_death_derivation_version()}</span>).
        Failure, wipe-cause, death or interrupt data is outdated, unknown, or incompletely rebuilt.
        Force reimport the source log for stale silver deaths or interrupts; a document-only rebuild cannot repair them.
        Rebuild gold outputs and encounter documents together after the source data is current.
      </p>
    </section>
    """
  end

  defp document_state_banner(%{state: :empty} = assigns) do
    ~H"""
    <section class="rounded-lg border border-zinc-700 bg-zinc-800 p-4">
      <h2 class="text-sm font-semibold uppercase tracking-wide text-zinc-300">
        Empty Encounter Document
      </h2>
      <p class="mt-2 text-sm text-zinc-400">
        This document exists, but it has no roster, deaths, failures, damage review rows,
        interrupt coverage, or observed mechanics. Rebuild documents after medallion rebuilds
        if this pull should have analysis data.
      </p>
    </section>
    """
  end

  defp document_state_banner(assigns), do: ~H""

  attr(:tab, :atom, required: true)
  attr(:active, :atom, required: true)
  attr(:count, :integer, default: nil)
  slot(:inner_block, required: true)

  defp tab_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "whitespace-nowrap border-b-2 px-1 pb-3 text-sm font-medium transition-colors",
        if(@active == @tab,
          do: "border-wow-gold text-wow-gold",
          else: "border-transparent text-zinc-400 hover:border-zinc-600 hover:text-zinc-200"
        )
      ]}
    >
      {render_slot(@inner_block)}
      <span :if={@count} class="ml-1 text-zinc-500">({@count})</span>
    </button>
    """
  end

  attr(:title, :string, required: true)
  attr(:body, :string, required: true)

  defp placeholder_panel(assigns) do
    ~H"""
    <section class="rounded-lg border border-dashed border-zinc-700 bg-zinc-800 p-6">
      <h2 class="text-lg font-semibold text-zinc-100">{@title}</h2>
      <p class="mt-2 text-sm text-zinc-400">{@body}</p>
    </section>
    """
  end

  attr(:label, :string, required: true)
  attr(:value, :string, required: true)

  defp metadata_item(assigns) do
    ~H"""
    <div>
      <div class="text-xs font-medium uppercase tracking-wide text-zinc-500">{@label}</div>
      <div class="mt-1 text-sm text-zinc-100">{@value}</div>
    </div>
    """
  end

  attr(:label, :string, required: true)
  attr(:value, :integer, required: true)

  defp count_item(assigns) do
    ~H"""
    <div class="rounded border border-zinc-700 bg-zinc-900 px-3 py-2">
      <div class="text-xs font-medium uppercase tracking-wide text-zinc-500">{@label}</div>
      <div class="mt-1 text-lg font-semibold text-zinc-100">{@value}</div>
    </div>
    """
  end

  attr(:label, :string, required: true)
  attr(:value, :string, required: true)
  attr(:detail, :string, required: true)
  attr(:tone, :atom, default: :neutral)

  defp signal_item(assigns) do
    ~H"""
    <div class={["rounded border px-3 py-2", signal_item_class(@tone)]}>
      <div class="text-xs font-medium uppercase tracking-wide opacity-75">{@label}</div>
      <div class="mt-1 text-lg font-semibold">{@value}</div>
      <div class="mt-1 text-xs opacity-80">{@detail}</div>
    </div>
    """
  end

  attr(:label, :string, required: true)
  attr(:value, :string, required: true)
  attr(:tone, :atom, default: :neutral)

  defp pull_stat(assigns) do
    ~H"""
    <div class={["rounded border px-3 py-2", pull_stat_class(@tone)]}>
      <div class="text-xs font-medium uppercase tracking-wide opacity-75">{@label}</div>
      <div class="mt-1 text-xl font-semibold">{@value}</div>
    </div>
    """
  end

  attr(:label, :string, required: true)
  attr(:value, :string, required: true)

  defp metric_item(assigns) do
    ~H"""
    <div class="rounded border border-zinc-700 bg-zinc-800 px-3 py-2">
      <div class="text-xs font-medium uppercase tracking-wide text-zinc-500">{@label}</div>
      <div class="mt-1 text-lg font-semibold text-zinc-100">{@value}</div>
    </div>
    """
  end

  defp transition(socket, event) do
    {:ok, status, data, effects} =
      DetailState.step(socket.assigns.detail_status, event, socket.assigns.detail_state)

    socket =
      socket
      |> assign(:detail_status, status)
      |> assign(:detail_state, data)
      |> assign(Map.drop(data, [:players]))
      |> assign(:document_state, banner_state(status))

    Enum.reduce(effects, socket, &apply_effect/2)
  end

  defp banner_state(:stale), do: {:stale, Documents.current_derivation_version()}
  defp banner_state(status), do: status

  defp apply_effect(:patch_tab, socket) do
    push_patch(socket,
      to: dock_path(socket.assigns, socket.assigns.dock_selection)
    )
  end

  defp apply_effect(_effect, socket), do: socket

  defp normalize_failure_preview(failure_preview) do
    Map.put_new(
      failure_preview,
      :diagnostics,
      get_in(failure_preview, [:operator, :diagnostics]) || []
    )
  end

  # Before schema 3, only the observed spell carried the classification.
  defp normalize_pull_review(%{schema_version: version} = document) when version in [1, 2] do
    classifications =
      Map.new(document.observed_mechanics.mechanics, &{&1.spell_id, Map.get(&1, :classification)})

    Map.update!(document.pull_review, :damage_taken_spells, fn spells ->
      Enum.map(spells, &Map.put_new(&1, :classification, classifications[&1.spell_id]))
    end)
  end

  defp normalize_pull_review(document), do: document.pull_review

  defp normalize_observed_mechanics(observed_mechanics) do
    Map.update(observed_mechanics, :mechanics, [], fn mechanics ->
      Enum.map(mechanics, fn mechanic ->
        operator = Map.get(mechanic, :operator, %{})

        mechanic
        |> Map.put_new(:catalog, Map.get(operator, :catalog))
        |> Map.put_new(:criteria, Map.get(operator, :criteria, []))
        |> Map.put_new(:rule_status, Map.get(operator, :rule_status))
        |> Map.put_new(:diagnostics, Map.get(operator, :diagnostics, []))
      end)
    end)
  end

  defp player_class_style(nil), do: nil
  defp player_class_style(class_id), do: "color: #{WowClass.class_color(class_id)}"

  defp format_class(nil), do: "Unknown"
  defp format_class(class_id), do: WowClass.class_name(class_id)

  defp format_spec(nil), do: "Unknown"
  defp format_spec(spec_id), do: WowClass.spec_name(spec_id)

  defp format_role(role, spec_id)

  defp format_role(role, spec_id) when not is_nil(spec_id) do
    case WowClass.role_from_spec(spec_id) do
      nil -> format_role_value(role)
      role -> format_role_value(role)
    end
  end

  defp format_role(role, _spec_id), do: format_role_value(role)

  defp format_role_value(nil), do: "Unknown"

  defp format_role_value(role) do
    role
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp pull_stat_class(:danger), do: "border-red-800/70 bg-red-950/30 text-red-100"
  defp pull_stat_class(:warning), do: "border-yellow-800/70 bg-yellow-950/30 text-yellow-100"
  defp pull_stat_class(:ok), do: "border-emerald-800/70 bg-emerald-950/20 text-emerald-100"
  defp pull_stat_class(_tone), do: "border-zinc-700 bg-zinc-800 text-zinc-100"

  defp signal_item_class(:danger), do: "border-red-800/70 bg-red-950/30 text-red-100"
  defp signal_item_class(:warning), do: "border-yellow-800/70 bg-yellow-950/30 text-yellow-100"
  defp signal_item_class(:ok), do: "border-emerald-800/70 bg-emerald-950/20 text-emerald-100"
  defp signal_item_class(_tone), do: "border-zinc-700 bg-zinc-900 text-zinc-100"

  defp total_damage_done(players) do
    players |> Enum.map(& &1.total_damage) |> Enum.sum()
  end

  defp damage_done_status(%{death_count: 0}), do: "Survived"

  defp damage_done_status(%{early_death: true, first_death_ms: first_death_ms}) do
    "Early death at #{format_ms(first_death_ms)}"
  end

  defp damage_done_status(%{death_count: death_count, first_death_ms: first_death_ms})
       when death_count > 0 do
    "Died at #{format_ms(first_death_ms)}"
  end

  defp damage_done_status(_player), do: "Unknown"

  defp missed_interrupt_count(%{spell_coverage: spells}) do
    spells |> Enum.map(&(&1.missed_casts || 0)) |> Enum.sum()
  end

  defp missed_interrupt_count(_coverage), do: 0

  defp top_damage_taken_value([spell | _rest]), do: format_number(spell.total_damage)
  defp top_damage_taken_value(_spells), do: "0"

  defp top_damage_taken_label([spell | _rest]) do
    "#{spell.spell_name || "Unknown"} · #{spell.hits} hit#{plural(spell.hits)}"
  end

  defp top_damage_taken_label(_spells), do: "no damage taken"

  defp total_debuff_applications(debuffs) do
    debuffs |> Enum.map(& &1.applications) |> Enum.sum()
  end

  defp format_roster_detail(nil), do: "players observed"
  defp format_roster_detail(group_size), do: "#{group_size} expected"

  defp pluralize_label(1, label), do: "1 #{label}"
  defp pluralize_label(count, label), do: "#{count} #{label}s"

  defp tagged_mechanic_count(mechanics), do: Enum.count(mechanics, &tagged_mechanic?/1)
  defp untagged_mechanic_count(mechanics), do: Enum.count(mechanics, &(not tagged_mechanic?(&1)))

  defp visible_mechanics(mechanics, true), do: mechanics
  defp visible_mechanics(mechanics, false), do: Enum.filter(mechanics, &tagged_mechanic?/1)

  defp tagged_mechanic?(mechanic) do
    not is_nil(mechanic.catalog) or mechanic.criteria != [] or mechanic.facts.failure_count > 0
  end

  defp impact_label(player) do
    [
      if(player.damage_hits > 0,
        do:
          "#{pluralize_label(player.damage_hits, "hit")} · #{format_number(player.total_damage)} damage"
      ),
      if(player.debuff_applications > 0,
        do: pluralize_label(player.debuff_applications, "application")
      )
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" · ")
  end

  defp suppressed?(spell), do: get_in(spell, [:classification, :actionability]) == "suppressed"

  defp damage_tag_label(%{classification: %{key: "unknown"}}), do: "Untagged"
  defp damage_tag_label(%{classification: %{label: label}}), do: label
  defp damage_tag_label(_), do: "Untagged"

  defp damage_tag_class(spell) do
    if get_in(spell, [:classification, :actionability]) in [nil, "unknown", "suppressed"],
      do: untagged_tag_class(),
      else: "rounded bg-sky-950 px-2 py-1 text-xs font-medium text-sky-300"
  end

  defp mechanic_tag_label(nil), do: "Untagged"

  defp mechanic_tag_label(%{catalog: %{mechanic_type: type}}), do: format_mechanic_type(type)

  defp mechanic_tag_label(%{criteria: [criterion | _rest]}),
    do: format_mechanic_type(criterion.mechanic_type)

  defp mechanic_tag_label(%{facts: %{failure_count: failure_count}}) when failure_count > 0,
    do: "Failure"

  defp mechanic_tag_label(_mechanic), do: "Untagged"

  defp mechanic_tag_class(nil), do: untagged_tag_class()

  defp mechanic_tag_class(%{catalog: %{mechanic_type: _type}}),
    do: "rounded bg-sky-950 px-2 py-1 text-xs font-medium text-sky-300"

  defp mechanic_tag_class(%{criteria: [_criterion | _rest]}),
    do: "rounded bg-sky-950 px-2 py-1 text-xs font-medium text-sky-300"

  defp mechanic_tag_class(%{facts: %{failure_count: failure_count}}) when failure_count > 0,
    do: "rounded bg-red-950 px-2 py-1 text-xs font-medium text-red-300"

  defp mechanic_tag_class(_mechanic), do: untagged_tag_class()

  defp untagged_tag_class,
    do: "rounded bg-zinc-700 px-2 py-1 text-xs font-medium text-zinc-300"

  defp visible_debuffs(%{boss: boss, all: all}, true),
    do: Enum.uniq_by(boss ++ all, &{&1.spell_id, &1.source_guid})

  defp visible_debuffs(%{boss: boss}, false), do: boss
  defp visible_debuffs(_debuffs, _show_player_debuffs), do: []

  defp format_debuff_source(%{source_type: :player}), do: "Player"
  defp format_debuff_source(%{source_type: "player"}), do: "Player"
  defp format_debuff_source(_debuff), do: "Encounter"

  defp format_value(nil), do: "Unknown"
  defp format_value(value), do: to_string(value)

  defp field(map, key) when is_map(map) and is_atom(key) do
    Map.get(map, key) || Map.get(map, Atom.to_string(key))
  end

  defp field(_map, _key), do: nil

  # Operator-only survival helpers (strip/table components live in
  # WeGoNextWeb.EncounterComponents since we-qop).
  defp empty_survival_usage, do: %{players: [], rollup: %{}}

  defp survival_rollup_line(survival_usage, key, roster) do
    guids = survival_usage |> field(:rollup) |> field(key)

    case guids do
      guids when is_list(guids) and guids != [] ->
        names_by_guid = Map.new(roster, &{field(&1, :player_guid), field(&1, :player_name)})
        Enum.map_join(guids, ", ", &(Map.get(names_by_guid, &1) || &1))

      _guids ->
        nil
    end
  end

  defp personal_usage_line(survival_usage, player_guid) do
    player =
      (field(survival_usage, :players) || [])
      |> Enum.find(&(field(&1, :player_guid) == player_guid))

    case player do
      nil ->
        "no usage data for this pull"

      player ->
        "#{field(player, :defensive_uses) || 0} defensives · " <>
          "#{field(player, :healthstone_uses) || 0} healthstones · " <>
          "#{field(player, :potion_uses) || 0} potions"
    end
  end

  defp format_mechanic_type(type) when is_atom(type),
    do: type |> Atom.to_string() |> format_mechanic_type()

  defp format_mechanic_type(type) when is_binary(type) do
    type
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  defp format_mechanic_type(type), do: to_string(type)

  defp mechanic_event_count(mechanic) do
    mechanic.observed.damage_hits + mechanic.observed.debuff_applications +
      mechanic.observed.interrupt_opportunities
  end

  defp mechanic_player_count(mechanic) do
    Enum.max([
      mechanic.observed.affected_players,
      mechanic.observed.debuffed_players,
      mechanic.observed.interrupt_target_count
    ])
  end

  defp format_observed_channels(mechanic) do
    channels =
      []
      |> maybe_add_observed_channel(mechanic.observed.damage_hits > 0, "damage")
      |> maybe_add_observed_channel(mechanic.observed.debuff_applications > 0, "debuff")
      |> maybe_add_observed_channel(mechanic.observed.interrupt_opportunities > 0, "interrupt")

    if channels == [] do
      "combat log"
    else
      Enum.join(channels, ", ")
    end
  end

  defp maybe_add_observed_channel(channels, false, _label), do: channels
  defp maybe_add_observed_channel(channels, _present, label), do: channels ++ [label]

  defp failure_preview_diagnostic_class(:blocked) do
    "rounded border border-amber-700/60 bg-amber-950/30 px-4 py-3 text-sm"
  end

  defp failure_preview_diagnostic_class(:warning) do
    "rounded border border-yellow-700/60 bg-yellow-950/30 px-4 py-3 text-sm"
  end

  defp failure_preview_diagnostic_class(_severity) do
    "rounded border border-zinc-700 bg-zinc-800 px-4 py-3 text-sm"
  end

  defp plural(1), do: ""
  defp plural(_count), do: "s"

  defp format_ms(ms) when is_integer(ms) do
    total_seconds = div(ms, 1000)
    minutes = div(total_seconds, 60)
    seconds = rem(total_seconds, 60)

    "#{minutes}:#{String.pad_leading(Integer.to_string(seconds), 2, "0")}"
  end

  defp format_ms(_ms), do: "0:00"

  defp format_optional_ms(nil), do: "None"
  defp format_optional_ms(ms), do: format_ms(ms)

  defp format_dangerous_event_type(:failure_damage), do: "Failure damage"
  defp format_dangerous_event_type(:death), do: "Death"
  defp format_dangerous_event_type(type), do: format_mechanic_type(type)

  defp format_confidence("high"), do: "High confidence"
  defp format_confidence("medium"), do: "Medium confidence"
  defp format_confidence("low"), do: "Low confidence"
  defp format_confidence(_confidence), do: "Unknown confidence"

  defp format_active_defensives([]), do: "None"

  defp format_active_defensives(defensives) do
    defensives
    |> Enum.map_join(", ", fn defensive ->
      "#{defensive.spell_name} (#{defensive.category})"
    end)
  end

  defp defensive_coverage_label(true), do: "Covered"
  defp defensive_coverage_label(false), do: "Uncovered"

  defp defensive_coverage_class(true) do
    "rounded bg-emerald-950 px-2 py-1 text-xs font-medium text-emerald-300"
  end

  defp defensive_coverage_class(false) do
    "rounded bg-red-950 px-2 py-1 text-xs font-medium text-red-300"
  end

  defp format_result(true), do: "Kill"
  defp format_result(false), do: "Wipe"
  defp format_result(_result), do: "Unknown"

  defp format_decimal(value) when is_float(value), do: :erlang.float_to_binary(value, decimals: 1)
  defp format_decimal(value), do: to_string(value)

  defp format_delta(nil), do: "No prior pull"
  defp format_delta(0), do: "0"
  defp format_delta(value) when value > 0, do: "+#{value}"
  defp format_delta(value), do: to_string(value)

  defp format_number_delta(nil), do: "No prior pull"
  defp format_number_delta(0), do: "0"
  defp format_number_delta(value) when value > 0, do: "+#{format_number(value)}"
  defp format_number_delta(value), do: "-#{format_number(abs(value))}"

  defp format_spell_counts([]), do: "None"

  defp format_spell_counts(spell_counts) do
    spell_counts
    |> Enum.take(3)
    |> Enum.map_join(", ", fn spell -> "#{spell.spell_name} x#{spell.count}" end)
  end

  defp format_datetime(nil), do: "Unknown"

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%b %d, %Y %I:%M %p")
  end

  defp not_found_message(:missing_document, source_encounter_key) do
    "No encounter document exists for source key #{source_encounter_key}. Rebuild encounter documents or verify the configured document store."
  end

  defp not_found_message(reason, source_encounter_key) do
    "Could not load encounter document #{source_encounter_key}: #{inspect(reason)}"
  end
end
