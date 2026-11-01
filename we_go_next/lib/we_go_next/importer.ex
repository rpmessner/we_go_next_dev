defmodule WeGoNext.Importer do
  @moduledoc """
  Imports combat log files into the database with incremental parsing support.

  Tracks byte offsets so subsequent imports only parse new content.
  """

  alias WeGoNext.{Repo, CombatLogFile, Encounter, CombatLogParser, Silver}
  alias WeGoNext.Encounters.Encounter, as: EncounterRecord
  alias WeGoNext.Bronze.CombatLogReconciler
  alias WeGoNext.Gold.{DimEncounter, RebuildEncounter}
  import Ecto.Query
  require Logger

  @doc """
  Imports a combat log file, creating or updating the CombatLogFile record.
  Returns {:ok, %{file: combat_log_file, new_encounters: count}} on success.

  Options:
    - :progress_topic - PubSub topic to broadcast progress updates to
    - :force_reimport - If true, deletes existing encounters and starts from byte 0
  """
  def import_log(file_path, user_id, opts \\ []) do
    case get_or_create_combat_log_file(file_path, user_id) do
      {:ok, clf} ->
        event = if Keyword.get(opts, :force_reimport, false), do: :reimport, else: :import

        WeGoNext.FileIngest.run(clf, event, &import_fresh_file(&1, event, opts), opts)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp import_fresh_file(clf, event, opts) do
    fresh = if event == :reimport, do: reset_for_reimport(clf), else: clf
    do_import(fresh, opts)
  end

  defp reset_for_reimport(clf) do
    # Preserve the existing public-only deletion scope pending an operator
    # decision. Preparation is atomic, and replay progress survives a crash.
    {:ok, prepared} =
      Repo.transaction(fn ->
        from(e in EncounterRecord, where: e.combat_log_file_id == ^clf.id)
        |> Repo.delete_all()

        clf |> Ecto.Changeset.change(reparse_from_byte: 0) |> Repo.update!()
      end)

    prepared
  end

  @doc """
  Syncs a combat log file, parsing only new content since last import.
  Accepts either a CombatLogFile struct or a file path string.
  """
  def sync_log(file_or_path)

  def sync_log(%CombatLogFile{} = clf) do
    WeGoNext.FileIngest.run(clf, :sync, &sync_fresh_file/1)
  end

  def sync_log(file_path) when is_binary(file_path) do
    case Repo.get_by(CombatLogFile, file_path: file_path) do
      nil -> {:error, :not_found}
      clf -> sync_log(clf)
    end
  end

  @doc """
  Lists all encounters for a combat log file.
  """
  def list_encounters(%CombatLogFile{id: id}, _opts \\ []) do
    EncounterRecord
    |> where([e], e.combat_log_file_id == ^id)
    |> order_by([e], asc: e.start_time)
    |> Repo.all()
  end

  @doc """
  Lists all encounters across all combat log files for a user.
  """
  def list_all_encounters(user_id) do
    EncounterRecord
    |> join(:inner, [e], clf in CombatLogFile, on: e.combat_log_file_id == clf.id)
    |> where([e, clf], clf.user_id == ^user_id)
    |> order_by([e], desc: e.start_time)
    |> Repo.all()
  end

  @doc """
  Gets an encounter by ID.
  """
  def get_encounter(id) do
    Repo.get(EncounterRecord, id)
  end

  @doc """
  Purges all encounters and events for a combat log file.
  Also deletes the combat log file record itself.
  """
  def purge_log(combat_log_file_id) do
    # Delete encounters (cascade will handle encounter_events if table still exists)
    from(e in EncounterRecord, where: e.combat_log_file_id == ^combat_log_file_id)
    |> Repo.delete_all()

    # Delete the combat log file record
    from(clf in CombatLogFile, where: clf.id == ^combat_log_file_id)
    |> Repo.delete_all()

    :ok
  end

  @doc """
  Toggles the is_reset flag on an encounter.
  Returns {:ok, updated_encounter} or {:error, changeset}.
  """
  def toggle_reset(encounter_id) do
    case Repo.get(EncounterRecord, encounter_id) do
      nil ->
        {:error, :not_found}

      encounter ->
        encounter
        |> Ecto.Changeset.change(is_reset: not encounter.is_reset)
        |> Repo.update()
    end
  end

  @doc """
  Converts an Ecto encounter record to the in-memory struct for legacy
  diagnostics and silver projection parity checks.
  """
  def to_encounter_struct(%EncounterRecord{} = enc) do
    EncounterRecord.to_encounter_struct(enc)
  end

  @doc "Whether bytes or unfinished medallion work need another sync (including retry without file growth)."
  def sync_needed?(%CombatLogFile{} = clf) do
    not is_nil(clf.reparse_from_byte) or
      (clf.last_parsed_byte || 0) < (clf.file_size || 0) or
      CombatLogFile.has_new_content?(clf) or pending_medallion?(clf)
  end

  # Private functions

  defp sync_fresh_file(clf) do
    if sync_needed?(clf) do
      do_import(clf)
    else
      {:ok, %{file: clf, new_encounters: 0, medallion_results: []}}
    end
  end

  defp get_or_create_combat_log_file(file_path, user_id) do
    case Repo.get_by(CombatLogFile, file_path: file_path) do
      nil ->
        with {:ok, nil} <- CombatLogReconciler.reconcile_archive_move(file_path, user_id),
             {:ok, attrs} <- CombatLogFile.attrs_from_file(file_path, user_id) do
          %CombatLogFile{}
          |> CombatLogFile.changeset(attrs)
          |> Repo.insert()
        else
          {:ok, %CombatLogFile{} = combat_log_file} -> {:ok, combat_log_file}
          {:error, reason} -> {:error, reason}
        end

      existing ->
        {:ok, existing}
    end
  end

  defp do_import(%CombatLogFile{} = clf, opts \\ []) do
    case ensure_importable_file(clf) do
      {:ok, %CombatLogFile{} = importable_clf} ->
        do_import_existing_file(importable_clf, opts)

      {:skip, %CombatLogFile{} = skipped_clf} ->
        {:ok, %{file: skipped_clf, new_encounters: 0}}
    end
  end

  defp broadcast_import_progress(topic, _bytes_read, _total_bytes, _idx)
       when topic in [nil, false], do: nil

  defp broadcast_import_progress(topic, bytes_read, total_bytes, idx) do
    Phoenix.PubSub.broadcast(
      WeGoNext.PubSub,
      topic,
      {:import_progress,
       %{bytes_read: bytes_read, total_bytes: total_bytes, encounters_found: idx}}
    )
  end

  defp do_import_existing_file(%CombatLogFile{} = clf, opts) do
    start_byte = clf.reparse_from_byte || clf.last_parsed_byte || 0

    progress_topic = Keyword.get(opts, :progress_topic)

    case CombatLogParser.scan_boundaries(clf.file_path, start_byte) do
      {:ok, boundaries, end_byte} ->
        boundaries = Enum.filter(boundaries, &importable_boundary?(&1, clf))
        parsed_end_byte = completed_boundary_end_byte(boundaries, start_byte)

        results =
          boundaries
          |> Enum.with_index(1)
          |> Enum.map(fn {boundary, idx} ->
            result = insert_or_fetch_encounter_from_boundary(boundary, clf)

            # Broadcast progress
            broadcast_import_progress(progress_topic, boundary.end_byte, end_byte, idx)

            result
          end)

        new_encounters =
          Enum.count(results, fn
            {:inserted, %EncounterRecord{}} -> true
            {:existing, %EncounterRecord{}} -> false
          end)

        pending_encounters =
          EncounterRecord
          |> where([e], e.combat_log_file_id == ^clf.id and e.medallion_state != "complete")
          |> order_by([e], asc: e.start_byte)
          |> Repo.all()

        # Final progress update. Only advance to completed encounter boundaries:
        # current logs may contain flushed lines for an in-progress pull without
        # an ENCOUNTER_END yet, and advancing into those bytes would make the
        # later completed pull invisible to incremental imports.
        {:ok, updated_clf} = update_file_progress(clf, parsed_end_byte)

        medallion_results = run_medallion_imports(pending_encounters, updated_clf, opts)
        updated_clf = finish_reparse(updated_clf, parsed_end_byte)

        broadcast_pipeline(
          updated_clf.id,
          :open_pull,
          WeGoNext.Tonight.OpenPull.read(updated_clf)
        )

        {:ok,
         %{
           file: updated_clf,
           new_encounters: new_encounters,
           medallion_results: medallion_results
         }}

      {:error, reason} ->
        updated_clf = Repo.get!(CombatLogFile, clf.id)
        {:error, %{reason: reason, file: updated_clf}}
    end
  end

  defp finish_reparse(%CombatLogFile{reparse_from_byte: nil} = clf, _end_byte), do: clf

  defp finish_reparse(clf, end_byte) when end_byte >= clf.last_parsed_byte do
    clf |> Ecto.Changeset.change(reparse_from_byte: nil) |> Repo.update!()
  end

  defp finish_reparse(clf, _end_byte), do: clf

  defp ensure_importable_file(%CombatLogFile{} = clf) do
    if File.regular?(clf.file_path) do
      CombatLogFile.refresh_fingerprint(clf)
    else
      case CombatLogReconciler.reconcile_missing_file(clf) do
        {:ok, %CombatLogFile{} = reconciled_clf} ->
          {:ok, reconciled_clf}

        {:ok, nil} ->
          Logger.warning(
            "Skipping missing combat log #{clf.file_path}; no archived replacement found"
          )

          {:skip, clf}

        {:error, reason} ->
          Logger.warning(
            "Skipping missing combat log #{clf.file_path}; archive reconciliation failed: #{inspect(reason)}"
          )

          {:skip, clf}
      end
    end
  end

  # Challenge-mode records describe a run, not a completed boss pull. Orphan
  # encounter ends have no byte range to project. Neither can advance the cursor:
  # a boss pull may still be open before this metadata in an appended live log.
  defp importable_boundary?(%{boundary_type: :encounter}, _clf), do: true

  defp importable_boundary?(%{boundary_type: type} = boundary, clf) do
    Logger.warning(
      "Skipping #{type} in combat log #{clf.file_path}: not a completed encounter " <>
        "(byte #{Map.get(boundary, :end_byte) || Map.get(boundary, :start_byte)})"
    )

    false
  end

  defp completed_boundary_end_byte([], start_byte), do: start_byte

  defp completed_boundary_end_byte(boundaries, _start_byte) do
    boundaries
    |> List.last()
    |> Map.fetch!(:end_byte)
  end

  defp pending_medallion?(clf) do
    Repo.exists?(
      from(e in EncounterRecord,
        where: e.combat_log_file_id == ^clf.id and e.medallion_state != "complete"
      )
    )
  end

  defp run_medallion_imports(encounters, %CombatLogFile{} = clf, opts) do
    Enum.map(encounters, fn encounter ->
      meta = pipeline_meta(encounter)

      broadcast_pipeline(clf.id, :encounter_end, meta)

      event =
        if encounter.success == false and encounter.fight_time_ms < 10_000,
          do: :imported_short_reset,
          else: :imported

      broadcast_pipeline(clf.id, event, meta)

      case run_medallion_import(encounter, clf, opts) do
        {:ok, _result} = ok ->
          encounter
          |> Ecto.Changeset.change(medallion_state: "complete", medallion_error: nil)
          |> Repo.update!()

          broadcast_pipeline(clf.id, :checks_done, meta)
          ok

        {:error, reason} = error ->
          encounter
          |> Ecto.Changeset.change(medallion_state: "failed", medallion_error: inspect(reason))
          |> Repo.update!()

          broadcast_pipeline(clf.id, :step_failed, Map.put(meta, :error, inspect(reason)))

          Logger.warning(
            "Failed medallion import for encounter #{encounter.id}: #{inspect(reason)}"
          )

          error
      end
    end)
  end

  defp run_medallion_import(%EncounterRecord{} = encounter, %CombatLogFile{} = clf, opts) do
    meta = pipeline_meta(encounter)

    with {:ok, events} <- parse_events_for_encounter(clf, encounter),
         {:ok, dim_encounter} <- get_or_create_dim_encounter(encounter, clf),
         {:ok, %{counts: silver_counts}} <-
           Silver.project_and_persist(dim_encounter, events: events),
         :ok <- broadcast_pipeline(clf.id, :projected, meta),
         {:ok, gold_result} <- RebuildEncounter.rebuild(dim_encounter, rebuild_opts(opts)) do
      broadcast_pipeline(clf.id, :built, meta)

      {:ok,
       %{
         encounter_id: encounter.id,
         dim_encounter_id: dim_encounter.id,
         silver_counts: silver_counts,
         fact_failure: gold_result.fact_failure,
         gold: gold_result
       }}
    end
  end

  defp pipeline_meta(encounter) do
    Map.take(encounter, [:start_byte, :name, :fight_time_ms, :success])
  end

  defp broadcast_pipeline(file_id, event, meta) do
    Phoenix.PubSub.broadcast(
      WeGoNext.PubSub,
      "pull_pipeline",
      {:pull_pipeline, file_id, event, meta}
    )
  end

  defp rebuild_opts(opts) do
    opts
    |> Keyword.take([:generate_document])
  end

  defp parse_events_for_encounter(%CombatLogFile{} = clf, %EncounterRecord{} = encounter) do
    CombatLogParser.parse_events(
      clf.file_path,
      encounter.start_byte,
      encounter.end_byte,
      format_timestamp(encounter.start_time)
    )
  end

  defp get_or_create_dim_encounter(%EncounterRecord{} = encounter, %CombatLogFile{} = clf) do
    case fetch_dim_encounter(encounter, clf) do
      %DimEncounter{} = dim_encounter ->
        {:ok, dim_encounter}

      nil ->
        %DimEncounter{}
        |> DimEncounter.changeset(dim_encounter_attrs(encounter, clf))
        |> Repo.insert()
    end
  end

  defp fetch_dim_encounter(%EncounterRecord{} = encounter, %CombatLogFile{} = clf) do
    query =
      DimEncounter
      |> where([d], d.start_byte == ^encounter.start_byte)
      |> order_by([d], asc: d.id)
      |> limit(1)

    query =
      if is_binary(clf.head_sha256) do
        where(query, [d], d.source_head_sha256 == ^clf.head_sha256)
      else
        where(query, [d], d.source_file_path == ^clf.file_path)
      end

    Repo.one(query)
  end

  defp dim_encounter_attrs(%EncounterRecord{} = encounter, %CombatLogFile{} = clf) do
    %{
      source_file_path: clf.file_path,
      source_head_sha256: clf.head_sha256,
      wow_encounter_id: encounter.wow_encounter_id,
      name: encounter.name,
      difficulty_id: encounter.difficulty_id,
      difficulty_name: encounter.difficulty_name,
      group_size: encounter.group_size,
      instance_id: encounter.instance_id,
      start_time: encounter.start_time,
      end_time: encounter.end_time,
      success: encounter.success,
      fight_time_ms: encounter.fight_time_ms,
      start_byte: encounter.start_byte,
      end_byte: encounter.end_byte
    }
  end

  defp insert_or_fetch_encounter_from_boundary(boundary, clf) do
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

    # Parse the start timestamp to get a NaiveDateTime for the encounter record
    start_time = parse_wow_timestamp(boundary.start_timestamp)
    end_time = parse_wow_timestamp(boundary.end_timestamp)

    difficulty_name = Encounter.difficulty_name_for(boundary.difficulty_id)

    encounter_attrs = %{
      wow_encounter_id: boundary.wow_encounter_id,
      name: boundary.name,
      difficulty_id: boundary.difficulty_id,
      difficulty_name: difficulty_name,
      group_size: boundary.group_size,
      instance_id: boundary.instance_id,
      start_time: start_time,
      end_time: end_time,
      success: boundary.success,
      fight_time_ms: boundary.fight_time_ms,
      start_byte: boundary.start_byte,
      end_byte: boundary.end_byte,
      combat_log_file_id: clf.id,
      is_reset: detect_reset?(boundary),
      medallion_state: "pending",
      inserted_at: now,
      updated_at: now
    }

    {inserted_count, _result} =
      Repo.insert_all(
        EncounterRecord,
        [encounter_attrs],
        on_conflict: :nothing,
        conflict_target: [:combat_log_file_id, :start_time]
      )

    # Update last_parsed_byte after each encounter
    update_file_progress(clf, boundary.end_byte)

    encounter = fetch_encounter_for_boundary!(clf.id, start_time)

    case inserted_count do
      1 -> {:inserted, encounter}
      0 -> {:existing, encounter}
    end
  end

  defp fetch_encounter_for_boundary!(combat_log_file_id, start_time) do
    Repo.get_by!(EncounterRecord,
      combat_log_file_id: combat_log_file_id,
      start_time: start_time
    )
  end

  # Parse WoW timestamp string "M/DD/YYYY HH:MM:SS.mmm-TZ" into DateTime
  defp parse_wow_timestamp(ts_str) when is_binary(ts_str) do
    # Strip timezone offset
    [datetime_part | _] = String.split(ts_str, ~r/[-+](?=\d+$)/)

    case String.split(datetime_part, " ") do
      [date_part, time_part] ->
        [month, day, year] = String.split(date_part, "/")
        [time_str, ms_str] = String.split(time_part, ".")
        [hour, minute, second] = String.split(time_str, ":")

        {:ok, naive} =
          NaiveDateTime.new(
            String.to_integer(year),
            String.to_integer(month),
            String.to_integer(day),
            String.to_integer(hour),
            String.to_integer(minute),
            String.to_integer(second),
            String.to_integer(ms_str) * 1000
          )

        DateTime.from_naive!(naive, "Etc/UTC")

      _ ->
        nil
    end
  end

  # Format a DateTime back to the WoW timestamp format for CombatLogParser
  defp format_timestamp(%DateTime{} = dt) do
    ms = div(dt.microsecond |> elem(0), 1000)

    "#{dt.month}/#{dt.day}/#{dt.year} #{String.pad_leading("#{dt.hour}", 2, "0")}:#{String.pad_leading("#{dt.minute}", 2, "0")}:#{String.pad_leading("#{dt.second}", 2, "0")}.#{ms}-0"
  end

  defp format_timestamp(%NaiveDateTime{} = dt) do
    ms = div(dt.microsecond |> elem(0), 1000)

    "#{dt.month}/#{dt.day}/#{dt.year} #{String.pad_leading("#{dt.hour}", 2, "0")}:#{String.pad_leading("#{dt.minute}", 2, "0")}:#{String.pad_leading("#{dt.second}", 2, "0")}.#{ms}-0"
  end

  defp format_timestamp(nil), do: "1/1/2000 00:00:00.000-0"

  # Auto-detect reset pulls: wipes under 15 seconds are almost certainly resets.
  # Kills are never flagged — could be an old instance farm.
  @reset_threshold_ms 15_000

  defp detect_reset?(%{success: true}), do: false

  defp detect_reset?(%{fight_time_ms: ms}) when is_integer(ms) and ms < @reset_threshold_ms,
    do: true

  defp detect_reset?(_), do: false

  defp update_file_progress(%CombatLogFile{} = clf, end_byte) do
    # Get updated file stats for mtime only
    # IMPORTANT: Use end_byte as file_size, not current disk size!
    # This avoids a race condition where WoW writes more data between
    # parsing and this update, causing us to skip content.
    {:ok, %{mtime: mtime}} = File.stat(clf.file_path)

    mtime_dt =
      NaiveDateTime.from_erl!(mtime)
      |> DateTime.from_naive!("Etc/UTC")
      |> DateTime.truncate(:second)

    from(f in CombatLogFile,
      where: f.id == ^clf.id,
      update: [
        set: [
          last_parsed_byte: fragment("GREATEST(?, ?)", f.last_parsed_byte, ^end_byte),
          reparse_from_byte:
            fragment(
              "CASE WHEN ? IS NULL THEN NULL ELSE GREATEST(?, ?) END",
              f.reparse_from_byte,
              f.reparse_from_byte,
              ^end_byte
            ),
          last_parsed_at: ^DateTime.truncate(DateTime.utc_now(), :second),
          file_size: ^end_byte,
          file_mtime: ^mtime_dt
        ]
      ]
    )
    |> Repo.update_all([])

    {:ok, Repo.get!(CombatLogFile, clf.id)}
  end
end
