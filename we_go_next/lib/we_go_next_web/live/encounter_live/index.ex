defmodule WeGoNextWeb.EncounterLive.Index do
  @moduledoc """
  LiveView for the encounter list / home page.

  Handles log file selection/import and renders the encounter list from
  generated encounter documents. Per-log management (reimport,
  Warcraft Logs links) lives at `/logs` (`WeGoNextWeb.LogLive.Index`).
  """
  use WeGoNextWeb, :live_view

  alias WeGoNext.{
    Accounts,
    CombatLogFile,
    Documents,
    FileWatcher,
    ImportWorker,
    Repo
  }

  alias WeGoNext.Gold.DimEncounter
  alias WeGoNextWeb.{DocumentIndexState, ImportStatus, LogSelectionState, SortState, WatchControl}

  alias WeGoNextWeb.Components.{EncounterList, LogSelector}
  import Ecto.Query

  # ============================================================================
  # Mount
  # ============================================================================

  @impl true
  def mount(_params, _session, socket) do
    user = Accounts.get_or_create_default_user()

    if connected?(socket) do
      Phoenix.PubSub.subscribe(WeGoNext.PubSub, "encounters")
      maybe_watch_logs_directory(user)
    end

    {encounter_records, documents_state} = document_records()

    log_files =
      case Accounts.list_combat_logs(user) do
        {:ok, files} -> files
        {:error, _} -> []
      end

    imported_logs = list_imported_logs(user.id)

    selector_logs = selector_logs(log_files, imported_logs, user.wow_logs_path)
    displayed_log = ensure_displayed_log(imported_logs)
    filter_log_id = if displayed_log, do: displayed_log.id, else: :all

    selected_log =
      if displayed_log,
        do: displayed_log.file_path,
        else: if(length(selector_logs) == 1, do: hd(selector_logs).full_path, else: "all")

    socket = ImportStatus.mount(socket, user.id)

    selected_log =
      if socket.assigns.import_status.state == :importing,
        do: socket.assigns.import_status.path,
        else: selected_log

    {:ok,
     socket
     |> assign(:page_title, "Encounters")
     |> assign(:user, user)
     |> assign(:documents_state, DocumentIndexState.project(:empty, documents_state))
     |> assign(:sort_direction, :asc)
     |> assign(:log_files, log_files)
     |> assign(:selector_logs, selector_logs)
     |> assign(:imported_logs, imported_logs)
     |> assign(:watch_log, newest_watchable_log(imported_logs))
     |> assign(:filter_log_id, filter_log_id)
     |> assign(
       :encounter_records,
       filter_records(encounter_records, filter_log_id, imported_logs)
     )
     |> assign(:selected_log, selected_log)
     |> assign(:selection_state, LogSelectionState.select(:all, selected_log, imported_logs))}
  end

  # ============================================================================
  # Event Handlers
  # ============================================================================

  @impl true
  def handle_event("select_log", params, socket) do
    path = params["log_path"]

    filter_log_id = filter_id_for_path(path, socket.assigns.imported_logs)

    {:noreply,
     socket
     |> assign(:selected_log, path)
     |> assign(:filter_log_id, filter_log_id)
     |> assign(
       :selection_state,
       LogSelectionState.select(
         socket.assigns.selection_state,
         path,
         socket.assigns.imported_logs
       )
     )
     |> assign_document_records()}
  end

  @impl true
  def handle_event("import_log", %{"log_path" => path}, socket) do
    path = String.trim(path)

    if path == "" do
      {:noreply, put_flash(socket, :error, "Please select a log file")}
    else
      do_import(socket, path)
    end
  end

  @impl true
  def handle_event("toggle_sort_direction", _params, socket) do
    {:ok, direction, _, [:store]} = SortState.step(socket.assigns.sort_direction, :toggle, %{})

    {:noreply,
     socket
     |> assign(:sort_direction, direction)
     |> push_event("store_session_preference", %{
       key: "encounter_sort_direction",
       value: Atom.to_string(direction)
     })}
  end

  @impl true
  def handle_event(
        "restore_session_preferences",
        %{"encounter_sort_direction" => direction},
        socket
      )
      when direction in ["asc", "desc"] do
    event = if direction == "asc", do: :restore_asc, else: :restore_desc
    {:ok, direction, _, []} = SortState.step(socket.assigns.sort_direction, event, %{})
    {:noreply, assign(socket, :sort_direction, direction)}
  end

  def handle_event("restore_session_preferences", _params, socket), do: {:noreply, socket}

  @impl true
  def handle_event("toggle_watch_enabled", %{"file_id" => file_id}, socket) do
    socket = WatchControl.toggle(socket, file_id)
    handle_info({:watch_changed, file_id}, socket)
  end

  # ============================================================================
  # Info Handlers (PubSub)
  # ============================================================================

  @impl true
  def handle_info({:import_complete, result}, socket) do
    case result do
      {:ok, count} ->
        imported_logs = list_imported_logs(socket.assigns.user.id)

        {:noreply,
         socket
         |> ImportStatus.refresh(socket.assigns.user.id)
         |> assign(:imported_logs, imported_logs)
         |> assign(:watch_log, newest_watchable_log(imported_logs))
         |> assign_filter_for_path(socket.assigns.selected_log)
         |> assign_document_records()
         |> assign_selector_logs()
         |> assign(
           :selection_state,
           LogSelectionState.select(
             socket.assigns.selection_state,
             socket.assigns.selected_log,
             imported_logs
           )
         )
         |> put_flash(:info, "Imported #{count} encounters")}

      {:error, _reason} ->
        {:noreply, ImportStatus.refresh(socket, socket.assigns.user.id)}
    end
  end

  @impl true
  def handle_info({:watch_stopped, file_id, _reason}, socket),
    do: handle_info({:watch_changed, file_id}, socket)

  def handle_info({:watch_changed, _file_id}, socket) do
    imported_logs = WatchControl.snapshot(socket.assigns.imported_logs)

    {:noreply,
     socket
     |> assign(:imported_logs, imported_logs)
     |> assign(:watch_log, newest_watchable_log(imported_logs))}
  end

  @impl true
  def handle_info({:import_started, _token}, socket),
    do: {:noreply, ImportStatus.refresh(socket, socket.assigns.user.id)}

  def handle_info(:reconcile_import, socket) do
    socket = ImportStatus.refresh(socket, socket.assigns.user.id)

    socket =
      if socket.assigns.import_status.state == :importing do
        socket
      else
        imported_logs = list_imported_logs(socket.assigns.user.id)

        socket
        |> assign(:imported_logs, imported_logs)
        |> assign(:watch_log, newest_watchable_log(imported_logs))
        |> assign_filter_for_path(socket.assigns.selected_log)
        |> assign_selector_logs()
        |> assign(
          :selection_state,
          LogSelectionState.select(
            socket.assigns.selection_state,
            socket.assigns.selected_log,
            imported_logs
          )
        )
        |> assign_document_records()
      end

    {:noreply, socket}
  end

  def handle_info({:encounters_loaded, _count}, socket) do
    {:noreply, assign_document_records(socket)}
  end

  @impl true
  def handle_info(
        {:import_progress, %{bytes_read: bytes, total_bytes: total, encounters_found: found}},
        socket
      ) do
    prev_found = socket.assigns.import_status.encounters_found

    socket =
      ImportStatus.progress(socket, %{
        bytes_read: bytes,
        total_bytes: total,
        encounters_found: found
      })

    socket =
      if socket.assigns.import_status.state == :importing and found > prev_found do
        imported_logs = list_imported_logs(socket.assigns.user.id)

        socket
        |> assign_document_records()
        |> assign(:imported_logs, imported_logs)
        |> assign(:watch_log, newest_watchable_log(imported_logs))
        |> assign_selector_logs()
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:log_rotated, new_clf, count}, socket) do
    FileWatcher.display(new_clf)
    imported_logs = list_imported_logs(socket.assigns.user.id)

    {:noreply,
     socket
     |> assign(:log_files, reload_log_files(socket.assigns.user))
     |> assign(:imported_logs, imported_logs)
     |> assign(:watch_log, newest_watchable_log(imported_logs))
     |> assign_selector_logs()
     |> assign(:selected_log, new_clf.file_path)
     |> assign(:filter_log_id, filter_id_for_path(new_clf.file_path, imported_logs))
     |> assign(
       :selection_state,
       LogSelectionState.select(socket.assigns.selection_state, new_clf.file_path, imported_logs)
     )
     |> assign_document_records()
     |> put_flash(
       :info,
       "Log rotation detected! Switched to #{Path.basename(new_clf.file_path)} (#{count} encounters)"
     )}
  end

  # ============================================================================
  # Render
  # ============================================================================

  @impl true
  def render(assigns) do
    ~H"""
    <div id="encounter-index" phx-hook="SessionPreferences" class="space-y-6">
      <div class="flex items-center justify-between">
        <h1 class="text-2xl font-bold text-wow-gold">WoW Raid Diagnostic Tool</h1>
        <div class="flex items-center gap-4">
          <.link navigate={~p"/logs"} class="text-sm text-zinc-400 hover:text-zinc-200">
            Logs
          </.link>
          <.link navigate={~p"/analysis"} class="text-sm text-zinc-400 hover:text-zinc-200">
            Analysis
          </.link>
          <.link navigate={~p"/failures"} class="text-sm text-zinc-400 hover:text-zinc-200">
            Failures
          </.link>
          <.link navigate={~p"/settings"} class="text-sm text-zinc-400 hover:text-zinc-200">
            Settings
          </.link>
        </div>
      </div>

      <LogSelector.render
        user={@user}
        log_files={@selector_logs}
        selected_log={@selected_log}
        import_enabled={@selection_state != :all}
        reimport={@selection_state == :imported}
        import_status={@import_status}
        watch_log={@watch_log}
      />

      <EncounterList.render
        encounter_records={@encounter_records}
        sort_direction={@sort_direction}
        show_sort_control={true}
        log_files={@log_files}
        loading={@import_status.state == :importing}
      />

      <section
        :if={@encounter_records == [] && @import_status.state != :importing && @documents_state.state == :empty}
        class="rounded-lg border border-zinc-700 bg-zinc-800 p-6"
      >
        <h2 class="text-lg font-semibold text-zinc-100">No Encounter Documents</h2>
        <p class="mt-2 text-sm text-zinc-400">
          No generated encounter documents exist in the configured document store. Import or rebuild pulls to write
          <span class="font-mono text-zinc-300">index.json</span>
          and
          <span class="font-mono text-zinc-300">encounters/*.json</span>
          before the local detail UI can render them.
        </p>
      </section>

      <section
        :if={@encounter_records == [] && @import_status.state != :importing && @documents_state.state == :unavailable}
        class="rounded-lg border border-red-800/70 bg-red-950/30 p-6"
      >
        <h2 class="text-lg font-semibold text-red-100">Document Store Unavailable</h2>
        <p class="mt-2 text-sm text-red-200">
          The encounter document index could not be read from the configured store:
          <span class="font-mono">{inspect(@documents_state.error)}</span>
        </p>
      </section>
    </div>
    """
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp do_import(socket, path) do
    Accounts.set_last_loaded_log(socket.assigns.user, path)
    user_id = socket.assigns.user.id

    force_reimport = imported_path?(path, socket.assigns.imported_logs)

    case ImportWorker.start_import(user_id, path, force_reimport: force_reimport) do
      :ok ->
        {:noreply,
         socket
         |> ImportStatus.refresh(user_id)
         |> assign(:selected_log, path)}

      {:already_importing, existing_path} ->
        {:noreply,
         socket
         |> ImportStatus.refresh(user_id)
         |> put_flash(:error, "Already importing #{Path.basename(existing_path)}")}
    end
  end

  # Rotation detection needs a directory to scan before any log is tracked
  # this session (dashboard opened before the raid's log exists).
  defp maybe_watch_logs_directory(%{wow_logs_path: nil}), do: :ok

  defp maybe_watch_logs_directory(user) do
    if is_nil(FileWatcher.current_file()) do
      FileWatcher.watch_directory(user.wow_logs_path, user.id)
    end

    :ok
  end

  defp reload_log_files(user) do
    case Accounts.list_combat_logs(user) do
      {:ok, files} -> files
      {:error, _} -> []
    end
  end

  defp assign_selector_logs(socket) do
    assign(
      socket,
      :selector_logs,
      selector_logs(
        socket.assigns.log_files,
        socket.assigns.imported_logs,
        socket.assigns.user.wow_logs_path
      )
    )
  end

  defp selector_logs(log_files, imported_logs, folder) do
    imported_options =
      Enum.map(imported_logs, fn log ->
        resolution = WeGoNext.Bronze.LogPath.resolve(log, folder)
        # Keep the option value keyed to provenance for selection and gold joins.
        %{
          full_path: log.file_path,
          resolution: resolution,
          filename: selector_filename(log, resolution),
          imported: true,
          filename_datetime: CombatLogFile.filename_datetime(log.file_path),
          encounter_count: log.encounter_count,
          first_encounter_start_at: log.first_encounter_start_at
        }
      end)

    imported_paths =
      Enum.reduce(imported_options, MapSet.new(), fn log, paths ->
        paths |> MapSet.put({:ok, log.full_path}) |> MapSet.put(log.resolution)
      end)

    discovered_options =
      log_files
      |> Enum.reject(&MapSet.member?(imported_paths, {:ok, &1.full_path}))
      |> Enum.map(&Map.put(&1, :imported, false))

    (imported_options ++ discovered_options)
    |> Enum.sort_by(&selector_log_order_key/1, :desc)
  end

  defp selector_filename(_log, {:ok, path}), do: Path.basename(path)

  defp selector_filename(log, {:error, reason}) do
    label = %{
      missing: "File missing",
      ambiguous: "Multiple matches",
      identity_mismatch: "File mismatch"
    }

    "#{Path.basename(log.file_path)} — #{label[reason]}"
  end

  defp selector_log_order_key(log) do
    datetime = log.filename_datetime
    {if(datetime, do: NaiveDateTime.to_erl(datetime), else: {{0, 1, 1}, {0, 0, 0}}), log.filename}
  end

  defp assign_document_records(socket) do
    {records, state} = document_records()

    socket
    |> assign(
      :encounter_records,
      filter_records(records, socket.assigns.filter_log_id, socket.assigns.imported_logs)
    )
    |> assign(
      :documents_state,
      DocumentIndexState.project(socket.assigns.documents_state.state, state)
    )
  end

  defp ensure_displayed_log(imported_logs) do
    case {FileWatcher.displayed_file(), imported_logs} do
      {nil, [%{id: id} | _rest]} ->
        log = Repo.get!(CombatLogFile, id)
        :ok = FileWatcher.display(log)
        log

      {displayed, _logs} ->
        displayed
    end
  end

  defp filter_id_for_path("all", _imported_logs), do: :all

  defp filter_id_for_path(path, imported_logs) do
    case Enum.find(imported_logs, &(&1.file_path == path)) do
      %{id: id} -> id
      nil -> :none
    end
  end

  defp imported_path?(path, imported_logs) when is_binary(path) do
    Enum.any?(imported_logs, &(&1.file_path == path))
  end

  defp imported_path?(_path, _imported_logs), do: false

  defp assign_filter_for_path(socket, path) do
    case Enum.find(socket.assigns.imported_logs, &(&1.file_path == path)) do
      %{id: id} -> assign(socket, :filter_log_id, id)
      nil -> socket
    end
  end

  defp filter_records(records, :all, _imported_logs), do: records
  defp filter_records(_records, :none, _imported_logs), do: []

  defp filter_records(records, log_id, imported_logs) do
    case Enum.find(imported_logs, &(&1.id == log_id)) do
      %{file_path: file_path} ->
        keys = log_source_keys(file_path)
        Enum.filter(records, &MapSet.member?(keys, &1.source_encounter_key))

      nil ->
        records
    end
  end

  defp log_source_keys(file_path) do
    DimEncounter
    |> where([d], d.source_file_path == ^file_path)
    |> select([d], d.source_encounter_key)
    |> Repo.all()
    |> MapSet.new()
  end

  defp document_records do
    case Documents.list_index() do
      {:ok, %{encounters: encounters}} when encounters != [] ->
        records =
          encounters
          |> Enum.reject(&reset_pull?/1)
          |> Enum.map(&document_index_record/1)
          |> Enum.sort_by(&{encounter_timestamp(&1.start_time), &1.source_encounter_key}, :asc)

        {records, :ready}

      {:ok, _index} ->
        {[], :empty}

      {:error, reason} ->
        {[], {:error, reason}}
    end
  end

  # Match the pull pipeline's reset boundary only for this list's display.
  # Keep documents and gold identities intact for Analysis and reference sets.
  defp reset_pull?(%{fight_time_ms: ms}) when is_number(ms), do: ms < 10_000
  defp reset_pull?(_entry), do: false

  defp document_index_record(entry) do
    %{
      id: entry.source_encounter_key,
      source_encounter_key: entry.source_encounter_key,
      name: entry.boss || "Unknown Encounter",
      wow_encounter_id: entry.wow_encounter_id,
      difficulty_id: entry.difficulty_id,
      difficulty_name: entry.difficulty_name || "Unknown",
      instance_id: Map.get(entry, :instance_id),
      start_time: entry.start_time,
      end_time: entry.end_time,
      success: entry.success,
      fight_time_ms: entry.fight_time_ms
    }
  end

  defp encounter_timestamp(%DateTime{} = start_time),
    do: DateTime.to_unix(start_time, :microsecond)

  defp encounter_timestamp(%NaiveDateTime{} = start_time),
    do: NaiveDateTime.diff(start_time, ~N[1970-01-01 00:00:00], :microsecond)

  defp encounter_timestamp(_start_time), do: 0

  defp list_imported_logs(user_id) do
    CombatLogFile
    |> where([clf], clf.user_id == ^user_id)
    |> join(:left, [clf], e in WeGoNext.Encounters.Encounter, on: e.combat_log_file_id == clf.id)
    |> group_by([clf], clf.id)
    |> select([clf, e], %{
      id: clf.id,
      file_path: clf.file_path,
      file_size: clf.file_size,
      last_parsed_byte: clf.last_parsed_byte,
      head_sha256: clf.head_sha256,
      head_bytes: clf.head_bytes,
      last_parsed_at: clf.last_parsed_at,
      encounter_count: count(e.id),
      first_encounter_start_at: min(e.start_time),
      source: clf.source,
      file_mtime: clf.file_mtime,
      watch_enabled: clf.watch_enabled
    })
    |> order_by([clf, e], desc_nulls_last: min(e.start_time), desc: clf.last_parsed_at)
    |> Repo.all()
    |> WatchControl.snapshot()
  end

  defp newest_watchable_log(imported_logs) do
    imported_logs
    |> Enum.filter(&(&1.source == :live))
    |> Enum.max_by(
      fn log ->
        datetime = CombatLogFile.filename_datetime(log.file_path)
        {if(datetime, do: NaiveDateTime.to_erl(datetime), else: {{0, 1, 1}, {0, 0, 0}}), log.id}
      end,
      fn -> nil end
    )
  end
end
