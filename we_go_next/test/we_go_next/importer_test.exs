defmodule WeGoNext.ImporterTest do
  use ExUnit.Case, async: false

  alias WeGoNext.Accounts.User
  alias WeGoNext.{CombatLogFile, Importer, Repo}
  alias WeGoNext.Encounters.Encounter, as: EncounterRecord
  alias WeGoNext.Gold.{DimEncounter, DimMechanicCriterion, FactFailure}

  alias WeGoNext.Silver.{
    DamageDone,
    DamageTaken,
    DamageTakenEvent,
    Death,
    DebuffApplication,
    InterruptOpportunity,
    PlayerInfo
  }

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    :ok = Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    original_documents_root = Application.fetch_env!(:we_go_next, :documents_root)

    documents_root =
      Path.join(System.tmp_dir!(), "wgn-documents-#{System.unique_integer([:positive])}")

    Application.put_env(:we_go_next, :documents_root, documents_root)

    dir = Path.join(System.tmp_dir!(), "wgn-importer-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)

    user =
      Repo.insert!(%User{
        name: "user-#{System.unique_integer([:positive])}",
        wow_logs_path: dir
      })

    on_exit(fn ->
      Application.put_env(:we_go_next, :documents_root, original_documents_root)
      File.rm_rf!(dir)
      File.rm_rf(documents_root)
    end)

    {:ok, dir: dir, user: user}
  end

  test "Forever imports the Taragaman kill with one observed player, not five", %{
    dir: dir,
    user: user
  } do
    log_path = Path.join(dir, "WoWCombatLog-121326_220536.txt")
    File.cp!(fixture_path("forever_ragefire_chasm.txt"), log_path)

    assert {:ok, %{new_encounters: 1, medallion_results: [{:ok, result}]}} =
             Importer.import_log(log_path, user.id)

    id = result.dim_encounter_id

    assert %DimEncounter{
             wow_encounter_id: "2733",
             name: "Taragaman the Hungerer",
             start_time: ~U[2026-12-13 22:12:49.724000Z],
             end_time: ~U[2026-12-13 22:13:03.423000Z],
             success: true,
             fight_time_ms: 13_692,
             group_size: 5,
             difficulty_id: 1,
             instance_id: "389"
           } = Repo.get!(DimEncounter, id)

    assert %PlayerInfo{
             player_guid: "Player-6936-00683A3E",
             player_name: "Aughra",
             spec_id: nil,
             class_id: 7,
             detected_role: "unknown",
             talents: talents
           } =
             Repo.get_by!(PlayerInfo, encounter_dim_id: id)

    assert length(talents) == 10
    done = Repo.all_by(DamageDone, encounter_dim_id: id)
    taken = Repo.all_by(DamageTaken, encounter_dim_id: id)
    assert Enum.sum_by(done, & &1.total_amount) == 2063
    assert Enum.sum_by(taken, & &1.total_amount) == 412

    # PARTY_KILL is in the pull; the boss UNIT_DIED is after END. No player died.
    assert Repo.all_by(Death, encounter_dim_id: id) == []
  end

  test "real M+ metadata is skipped and logged while boss pulls import", %{dir: dir, user: user} do
    log_path = Path.join(dir, "WoWCombatLog-041526_222621.txt")
    File.cp!(fixture_path("mplus_boundary_real_slice.txt"), log_path)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert {:ok, %{new_encounters: 2, medallion_results: results}} =
                 Importer.import_log(log_path, user.id)

        assert Enum.all?(results, &match?({:ok, _}, &1))
        assert Repo.aggregate(EncounterRecord, :count) == 2
        assert Repo.aggregate(DimEncounter, :count) == 2
      end)

    assert log =~ "challenge_mode_end"
    assert log =~ "challenge_mode_start"
    assert log =~ log_path
  end

  test "orphan encounter end is logged and does not prevent the next pull", %{
    dir: dir,
    user: user
  } do
    [_start | remaining] =
      fixture_path("mplus_boundary_real_slice.txt")
      |> File.read!()
      |> String.split("\n", trim: true)

    log_path = Path.join(dir, "WoWCombatLog-041526_222621.txt")
    encounter_lines = Enum.reject(remaining, &String.contains?(&1, "CHALLENGE_MODE_"))
    File.write!(log_path, Enum.join(encounter_lines, "\n") <> "\n")

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert {:ok, %{new_encounters: 1}} = Importer.import_log(log_path, user.id)
        assert Repo.aggregate(EncounterRecord, :count) == 1
      end)

    assert log =~ "orphan_encounter_end"
  end

  test "legacy parse ignores scanner diagnostics and run metadata" do
    assert {:ok, encounters} = WeGoNext.parse(fixture_path("mplus_boundary_real_slice.txt"))
    assert Enum.map(encounters, & &1.id) == ["3179", "2563"]
  end

  test "run metadata cannot move the cursor past an open boss pull", %{dir: dir, user: user} do
    [raid_start, raid_end, orphan_end, run_start, _restart, boss_start, boss_end, run_end] =
      fixture_path("mplus_boundary_real_slice.txt")
      |> File.read!()
      |> String.split("\n", trim: true)

    prefix = Enum.join([raid_start, raid_end], "\n") <> "\n"
    log_path = Path.join(dir, "WoWCombatLog-041526_222621.txt")
    File.write!(log_path, prefix)
    assert {:ok, %{file: file, new_encounters: 1}} = Importer.import_log(log_path, user.id)

    for metadata <- [orphan_end, run_start, run_end] do
      File.write!(log_path, prefix <> boss_start <> "\n" <> metadata <> "\n")

      ExUnit.CaptureLog.capture_log(fn ->
        assert {:ok, %{file: unchanged, new_encounters: 0}} = Importer.sync_log(file)
        assert unchanged.last_parsed_byte == byte_size(prefix)
      end)
    end

    File.write!(log_path, prefix <> boss_start <> "\n" <> boss_end <> "\n" <> run_end <> "\n")

    ExUnit.CaptureLog.capture_log(fn ->
      assert {:ok, %{file: completed, new_encounters: 1}} = Importer.sync_log(file)

      assert completed.last_parsed_byte ==
               byte_size(prefix <> boss_start <> "\n" <> boss_end <> "\n")

      assert Repo.aggregate(EncounterRecord, :count) == 2
    end)
  end

  test "sync_log fetches existing duplicate encounters without counting them as new", %{
    dir: dir,
    user: user
  } do
    source_path = fixture_path("combat_log_base.txt")
    log_path = Path.join(dir, "WoWCombatLog-112725_120000.txt")
    File.cp!(source_path, log_path)

    combat_log_file =
      insert_combat_log_file!(%{
        file_path: log_path,
        file_size: 0,
        user_id: user.id
      })

    existing =
      insert_encounter!(%{
        combat_log_file_id: combat_log_file.id,
        start_time: ~U[2025-11-27 12:00:01.000000Z],
        medallion_state: "complete"
      })

    assert {:ok, %{new_encounters: 0}} = Importer.sync_log(combat_log_file)

    assert Repo.aggregate(EncounterRecord, :count) == 1
    assert Repo.aggregate(DimEncounter, :count) == 0
    assert Repo.aggregate(DamageTaken, :count) == 0
    assert Repo.aggregate(FactFailure, :count) == 0

    persisted = Repo.get!(EncounterRecord, existing.id)
    assert persisted.end_byte == existing.end_byte
  end

  test "import_log runs silver and gold medallion path for newly inserted encounters", %{
    dir: dir,
    user: user
  } do
    source_path = fixture_path("combat_log_base.txt")
    log_path = Path.join(dir, "WoWCombatLog-112725_120000.txt")
    File.cp!(source_path, log_path)

    criterion =
      %DimMechanicCriterion{}
      |> DimMechanicCriterion.changeset(%{
        spell_id: 888_888,
        spell_name: "Crushing Blow",
        mechanic_type: "avoidable",
        boss_encounter_id: "2887",
        difficulty_id: 15,
        threshold: %{"max_hits" => 0}
      })
      |> Repo.insert!()

    assert {:ok, %{new_encounters: 1, medallion_results: [{:ok, medallion_result}]}} =
             Importer.import_log(log_path, user.id)

    assert %{
             damage_taken: 2,
             damage_taken_event: 2,
             damage_done: 1,
             death: 1,
             interrupt_opportunity: 1
           } =
             medallion_result.silver_counts

    assert %{inserted: 1} = medallion_result.fact_failure
    assert %{fact_failure: %{inserted: 1}} = medallion_result.gold

    dim_encounter = Repo.get!(DimEncounter, medallion_result.dim_encounter_id)
    assert dim_encounter.wow_encounter_id == "2887"
    assert dim_encounter.source_file_path == log_path

    assert Repo.aggregate(DimEncounter, :count) == 1
    assert Repo.aggregate(DamageTaken, :count) == 2
    assert Repo.aggregate(DamageTakenEvent, :count) == 2
    assert Repo.aggregate(DamageDone, :count) == 1
    assert Repo.aggregate(Death, :count) == 1
    assert Repo.aggregate(InterruptOpportunity, :count) == 1
    assert Repo.aggregate(DebuffApplication, :count) == 1
    assert Repo.aggregate(PlayerInfo, :count) == 3

    assert Repo.get!(DimMechanicCriterion, criterion.id).active

    assert %FactFailure{failure_count: 1, total_damage: 200_000} =
             Repo.get_by!(FactFailure,
               encounter_dim_id: dim_encounter.id,
               criterion_dim_id: criterion.id
             )

    assert {:ok, %{new_encounters: 0, medallion_results: []}} =
             Importer.import_log(log_path, user.id)

    assert Repo.aggregate(DimEncounter, :count) == 1
    assert Repo.aggregate(DamageTaken, :count) == 2
    assert Repo.aggregate(DamageTakenEvent, :count) == 2
    assert Repo.aggregate(FactFailure, :count) == 1
  end

  test "sync_log does not advance past an incomplete appended encounter", %{
    dir: dir,
    user: user
  } do
    live_content = File.read!(fixture_path("combat_log_base.txt"))
    second_encounter_content = File.read!(fixture_path("second_encounter.txt"))

    {incomplete_lines, [encounter_end_line]} =
      second_encounter_content
      |> String.split("\n", trim: true)
      |> Enum.split(-1)

    incomplete_content = Enum.join(incomplete_lines, "\n") <> "\n"
    encounter_end_line = encounter_end_line <> "\n"

    log_path = Path.join(dir, "WoWCombatLog-112725_120000.txt")
    File.write!(log_path, live_content)

    assert {:ok, %{file: live_file, new_encounters: 1}} =
             Importer.import_log(log_path, user.id)

    live_last_parsed_byte = live_file.last_parsed_byte
    assert live_last_parsed_byte == byte_size(live_content)

    File.write!(log_path, live_content <> incomplete_content)

    assert {:ok, %{file: unchanged_file, new_encounters: 0}} =
             Importer.sync_log(live_file)

    assert unchanged_file.last_parsed_byte == live_last_parsed_byte
    assert Repo.aggregate(EncounterRecord, :count) == 1

    File.write!(log_path, live_content <> incomplete_content <> encounter_end_line)

    assert {:ok, %{file: completed_file, new_encounters: 1}} =
             Importer.sync_log(unchanged_file)

    assert completed_file.last_parsed_byte == byte_size(File.read!(log_path))
    assert Repo.aggregate(EncounterRecord, :count) == 2

    assert %EncounterRecord{wow_encounter_id: "2888"} =
             Repo.get_by!(EncounterRecord,
               combat_log_file_id: live_file.id,
               start_time: ~U[2025-11-27 12:05:00.000000Z]
             )
  end

  @tag capture_log: true
  test "sync retries a failed medallion step even without new bytes", %{dir: dir, user: user} do
    log_path = Path.join(dir, "WoWCombatLog-112725_120000.txt")
    File.cp!(fixture_path("combat_log_base.txt"), log_path)
    root = Application.fetch_env!(:we_go_next, :documents_root)
    Application.put_env(:we_go_next, :documents_root, "/dev/null/blocked")

    assert {:ok, %{file: file, medallion_results: [{:error, _}]}} =
             Importer.import_log(log_path, user.id)

    assert %{medallion_state: "failed", medallion_error: ":enotdir"} =
             Repo.get_by!(EncounterRecord, combat_log_file_id: file.id)

    assert Importer.sync_needed?(file)
    Application.put_env(:we_go_next, :documents_root, root)

    assert {:ok, %{new_encounters: 0, medallion_results: [{:ok, _}]}} =
             Importer.sync_log(file)

    assert %{medallion_state: "complete", medallion_error: nil} =
             Repo.get_by!(EncounterRecord, combat_log_file_id: file.id)

    refute Importer.sync_needed?(Repo.get!(CombatLogFile, file.id))
  end

  test "sync resumes an interrupted force replay without lowering its high-water mark", %{
    dir: dir,
    user: user
  } do
    log_path = Path.join(dir, "WoWCombatLog-112725_120000.txt")
    File.cp!(fixture_path("combat_log_base.txt"), log_path)
    assert {:ok, %{file: file}} = Importer.import_log(log_path, user.id)
    # A crash after the atomic force-reimport preparation leaves the replay cursor
    # at zero and the old high-water mark intact, with no public boundaries.
    file = file |> Ecto.Changeset.change(reparse_from_byte: 0) |> Repo.update!()
    Repo.get_by!(EncounterRecord, combat_log_file_id: file.id) |> Repo.delete!()
    assert {:ok, %{file: resumed, new_encounters: 1}} = Importer.sync_log(file)
    assert resumed.last_parsed_byte == file.last_parsed_byte
    assert is_nil(resumed.reparse_from_byte)
    assert Repo.aggregate(EncounterRecord, :count) == 1
  end

  test "importer delegates gold rebuilds through the gold encounter boundary" do
    importer_source = File.read!("lib/we_go_next/importer.ex")

    refute importer_source =~ "FactFailure.rebuild_for_encounter"
    assert importer_source =~ "RebuildEncounter.rebuild"
  end

  test "cross-root replay uses the original row and cannot reset it without a match", %{
    dir: dir,
    user: user
  } do
    name = "WoWCombatLog-112725_120000.txt"
    old = Path.join([dir, "old", name])
    archive = Path.join([dir, "warcraftlogsarchive", "Archive-" <> name])
    File.mkdir_p!(Path.dirname(old))
    File.mkdir_p!(Path.dirname(archive))
    File.cp!(fixture_path("combat_log_base.txt"), old)
    assert {:ok, %{file: file, new_encounters: 1}} = Importer.import_log(old, user.id)
    File.rename!(old, archive)
    assert {:ok, [_]} = WeGoNext.Accounts.list_combat_logs(user)
    assert Repo.get!(CombatLogFile, file.id).file_path == old

    assert {:ok, %{file: replay, new_encounters: 1, medallion_results: [{:ok, _}]}} =
             Importer.import_log(old, user.id, force_reimport: true)

    assert replay.file_path == old
    assert Repo.one!(DimEncounter).source_file_path == old
    assert {:ok, %{file: same}} = Importer.import_log(archive, user.id)
    assert same.id == file.id
    live = Path.join(dir, name)
    File.cp!(archive, live)
    assert {:error, :ambiguous} = Importer.import_log(live, user.id)
    assert Repo.aggregate(CombatLogFile, :count) == 1
    File.rm!(live)
    File.rm!(archive)
    assert {:error, :missing} = Importer.import_log(old, user.id, force_reimport: true)
    assert Repo.one!(EncounterRecord).combat_log_file_id == file.id
  end

  test "import_log reconciles live log moved to archive and continues from preserved byte", %{
    dir: dir,
    user: user
  } do
    live_content = File.read!(fixture_path("combat_log_base.txt"))
    continuation_content = File.read!(fixture_path("second_encounter.txt"))

    archive_dir = Path.join(dir, "warcraftlogsarchive")
    File.mkdir_p!(archive_dir)

    live_path = Path.join(dir, "WoWCombatLog-112725_120000.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-112725_120000.txt")

    File.write!(live_path, live_content)

    assert {:ok, %{file: live_file, new_encounters: 1}} =
             Importer.import_log(live_path, user.id)

    first_encounter = Repo.get_by!(EncounterRecord, combat_log_file_id: live_file.id)
    live_last_parsed_byte = live_file.last_parsed_byte

    assert live_file.source == :live
    assert live_file.file_path == live_path
    assert live_last_parsed_byte == byte_size(live_content)
    assert Repo.aggregate(CombatLogFile, :count) == 1
    assert Repo.aggregate(EncounterRecord, :count) == 1

    File.rm!(live_path)
    File.write!(archive_path, live_content)

    assert {:ok, %{file: archived_file, new_encounters: 0}} =
             Importer.import_log(archive_path, user.id)

    assert archived_file.id == live_file.id
    assert archived_file.source == :warcraftlogs_archive
    assert archived_file.file_path == archive_path
    assert archived_file.last_parsed_byte == live_last_parsed_byte
    assert Repo.aggregate(CombatLogFile, :count) == 1
    assert Repo.aggregate(EncounterRecord, :count) == 1

    topic = "importer-move-continuation-#{System.unique_integer([:positive])}"
    Phoenix.PubSub.subscribe(WeGoNext.PubSub, topic)

    File.write!(archive_path, live_content <> "\n" <> continuation_content)

    assert {:ok, %{file: continued_file, new_encounters: 1}} =
             Importer.import_log(archive_path, user.id, progress_topic: topic)

    assert_receive {:import_progress,
                    %{
                      encounters_found: 1,
                      bytes_read: bytes_read,
                      total_bytes: total_bytes
                    }}

    refute_receive {:import_progress, %{encounters_found: 2}}, 50

    assert bytes_read == continued_file.last_parsed_byte
    assert total_bytes == continued_file.last_parsed_byte
    assert bytes_read > live_last_parsed_byte

    assert continued_file.id == live_file.id
    assert continued_file.file_path == archive_path
    assert continued_file.source == :warcraftlogs_archive
    assert Repo.aggregate(CombatLogFile, :count) == 1
    assert Repo.aggregate(EncounterRecord, :count) == 2

    assert Repo.get!(EncounterRecord, first_encounter.id).combat_log_file_id == live_file.id

    assert %EncounterRecord{wow_encounter_id: "2888"} =
             Repo.get_by!(EncounterRecord,
               combat_log_file_id: live_file.id,
               start_time: ~U[2025-11-27 12:05:00.000000Z]
             )
  end

  defp insert_combat_log_file!(attrs) do
    attrs =
      Map.merge(
        %{
          file_size: 0,
          file_mtime: DateTime.utc_now() |> DateTime.truncate(:second),
          last_parsed_byte: 0,
          source: :live
        },
        attrs
      )

    %CombatLogFile{}
    |> CombatLogFile.changeset(attrs)
    |> Repo.insert!()
  end

  defp insert_encounter!(attrs) do
    attrs =
      Map.merge(
        %{
          wow_encounter_id: "2887",
          name: "Test Boss",
          difficulty_id: 15,
          difficulty_name: "Heroic",
          group_size: 20,
          instance_id: "2652",
          end_time: ~U[2025-11-27 12:00:45.000000Z],
          success: false,
          fight_time_ms: 44_000,
          start_byte: 240,
          end_byte: 2_569,
          is_reset: false
        },
        attrs
      )

    %EncounterRecord{}
    |> EncounterRecord.changeset(attrs)
    |> Repo.insert!()
  end

  defp fixture_path(name) do
    Path.expand("../fixtures/#{name}", __DIR__)
  end
end
