defmodule WeGoNext.Bronze.CombatLogReconcilerTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias WeGoNext.Accounts
  alias WeGoNext.Accounts.User
  alias WeGoNext.Bronze.CombatLogReconciler
  alias WeGoNext.{CombatLogFile, FileWatcher, Importer, Repo}

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})

    dir = Path.join(System.tmp_dir!(), "wgn-reconciler-#{System.unique_integer([:positive])}")
    archive_dir = Path.join(dir, "warcraftlogsarchive")
    File.mkdir_p!(archive_dir)

    user =
      Repo.insert!(%User{
        name: "user-#{System.unique_integer([:positive])}",
        wow_logs_path: dir
      })

    on_exit(fn -> File.rm_rf!(dir) end)
    on_exit(fn -> WeGoNext.FileWatcherCleanup.stop() end)
    FileWatcher.stop_watching()

    {:ok, dir: dir, archive_dir: archive_dir, user: user}
  end

  test "reconcile_archive_move updates matching live row without changing progress", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    content = "COMBAT_LOG_VERSION,22\n" <> String.duplicate("same head\n", 600)
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, content <> "archive tail")

    live =
      insert_combat_log_file!(%{
        file_path: live_path,
        file_size: byte_size(content),
        source: :live,
        user_id: user.id,
        last_parsed_byte: 123,
        watch_enabled: true,
        head_sha256: sha256(binary_part(content, 0, min(byte_size(content), 4_096)))
      })

    assert {:ok, updated} = CombatLogReconciler.reconcile_archive_move(archive_path, user.id)

    assert updated.id == live.id
    assert updated.file_path == archive_path
    assert updated.source == :warcraftlogs_archive
    assert updated.last_parsed_byte == 123
    refute updated.watch_enabled
    assert updated.file_size == byte_size(content <> "archive tail")
    assert updated.head_sha256 == live.head_sha256
  end

  test "reconcile_archive_move does not match when fingerprint differs", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, "different archive content")

    live =
      insert_combat_log_file!(%{
        file_path: live_path,
        file_size: 1,
        source: :live,
        user_id: user.id,
        head_sha256: sha256("live content")
      })

    assert {:ok, nil} = CombatLogReconciler.reconcile_archive_move(archive_path, user.id)
    assert Repo.get!(CombatLogFile, live.id).file_path == live_path
  end

  test "reconcile_archive_move does not match when archive is smaller", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    archive_content = "small"
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, archive_content)

    insert_combat_log_file!(%{
      file_path: live_path,
      file_size: byte_size(archive_content) + 1,
      source: :live,
      user_id: user.id,
      head_sha256: sha256(archive_content)
    })

    assert {:ok, nil} = CombatLogReconciler.reconcile_archive_move(archive_path, user.id)
  end

  test "reconcile_archive_move allows weak fallback without head_sha256 and logs warning", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, "archive content")

    live =
      insert_combat_log_file!(%{
        file_path: live_path,
        file_size: 1,
        source: :live,
        user_id: user.id,
        last_parsed_byte: 456
      })

    log =
      capture_log(fn ->
        assert {:ok, updated} = CombatLogReconciler.reconcile_archive_move(archive_path, user.id)
        assert updated.id == live.id
        assert updated.last_parsed_byte == 456
      end)

    assert log =~ "without head_sha256"
    assert Repo.get!(CombatLogFile, live.id).file_path == archive_path
  end

  test "Accounts discovery reconciles archive moves", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    content = "COMBAT_LOG_VERSION,22\n"
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, content)

    live =
      insert_combat_log_file!(%{
        file_path: live_path,
        file_size: byte_size(content),
        source: :live,
        user_id: user.id,
        last_parsed_byte: 12,
        head_sha256: sha256(content)
      })

    assert {:ok, [%{full_path: ^archive_path, source: :warcraftlogs_archive}]} =
             Accounts.list_combat_logs(user)

    updated = Repo.get!(CombatLogFile, live.id)
    assert updated.file_path == archive_path
    assert updated.source == :warcraftlogs_archive
    assert updated.last_parsed_byte == 12
  end

  test "Accounts discovery stops watching an archived row but preserves its display", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    content = "COMBAT_LOG_VERSION,22\n"
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, content)

    live =
      insert_combat_log_file!(%{
        file_path: live_path,
        file_size: byte_size(content),
        source: :live,
        user_id: user.id,
        head_sha256: sha256(content)
      })

    FileWatcher.display(live)
    FileWatcher.watch(live)

    assert {:ok, _logs} = Accounts.list_combat_logs(user)
    assert FileWatcher.current_file() == nil
    assert %CombatLogFile{id: id, file_path: ^archive_path} = FileWatcher.displayed_file()
    assert id == live.id
  end

  test "Accounts discovery does not refresh FileWatcher for a different row", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    content = "COMBAT_LOG_VERSION,22\n"
    watched_path = Path.join(dir, "WoWCombatLog-051726_111133.txt")
    moved_live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, content)

    watched =
      insert_combat_log_file!(%{
        file_path: watched_path,
        file_size: 1,
        file_mtime: ~U[2026-05-17 11:11:33Z],
        source: :live,
        user_id: user.id
      })

    insert_combat_log_file!(%{
      file_path: moved_live_path,
      file_size: byte_size(content),
      file_mtime: ~U[2026-05-16 11:11:33Z],
      source: :live,
      user_id: user.id,
      head_sha256: sha256(content)
    })

    FileWatcher.watch(watched)

    assert {:ok, _logs} = Accounts.list_combat_logs(user)
    assert %CombatLogFile{id: id, file_path: ^watched_path} = FileWatcher.current_file()
    assert id == watched.id
  end

  test "Importer reuses reconciled archive row instead of inserting a new one", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    content = "not a parseable combat log"
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, content)

    live =
      insert_combat_log_file!(%{
        file_path: live_path,
        file_size: byte_size(content),
        source: :live,
        user_id: user.id,
        last_parsed_byte: 7,
        head_sha256: sha256(content)
      })

    assert {:ok, %{file: file, new_encounters: 0}} = Importer.import_log(archive_path, user.id)

    assert file.id == live.id
    assert file.file_path == archive_path
    assert Repo.aggregate(CombatLogFile, :count) == 1
  end

  test "Importer sync recovers a missing live path from archive", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    content = "not a parseable combat log"
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-051626_111133.txt")
    File.write!(archive_path, content)

    live =
      insert_combat_log_file!(%{
        file_path: live_path,
        file_size: byte_size(content),
        source: :live,
        user_id: user.id,
        last_parsed_byte: 5,
        head_sha256: sha256(content)
      })

    assert {:ok, %{file: file, new_encounters: 0}} = Importer.sync_log(live)

    assert file.id == live.id
    assert file.file_path == archive_path
    assert file.source == :warcraftlogs_archive
    assert Repo.aggregate(CombatLogFile, :count) == 1
  end

  test "Importer sync skips a missing live path when no archive match exists", %{
    dir: dir,
    user: user
  } do
    live_path = Path.join(dir, "WoWCombatLog-051626_111133.txt")

    live =
      insert_combat_log_file!(%{
        file_path: live_path,
        file_size: 20,
        source: :live,
        user_id: user.id,
        last_parsed_byte: 5
      })

    log =
      capture_log(fn ->
        assert {:ok, %{file: file, new_encounters: 0}} = Importer.sync_log(live)
        assert file.id == live.id
        assert file.file_path == live_path
      end)

    assert log =~ "no archived replacement found"
  end

  @tag capture_log: true
  test "an empty live registration grows and reconciles after archiving", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    live_path = Path.join(dir, "WoWCombatLog-071926_110643.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-071926_110643.txt")
    File.write!(live_path, "")
    assert {:ok, %{file: live}} = Importer.import_log(live_path, user.id)
    content = File.read!("test/fixtures/fingerprint/retail-boundaries.txt")
    File.write!(live_path, content)
    File.rename!(live_path, archive_path)

    assert {:ok, %CombatLogFile{} = archived} = CombatLogReconciler.reconcile_missing_file(live)
    assert archived.id == live.id
    assert archived.file_path == archive_path
    assert archived.head_sha256 == sha256(content)
  end

  test "a short live registration matches only its exact archive prefix", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    live_path = Path.join(dir, "WoWCombatLog-071926_110643.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-071926_110643.txt")
    content = File.read!("test/fixtures/fingerprint/retail-boundaries.txt")
    [header | _] = String.split(content, "\n")
    File.write!(live_path, header <> "\n")
    {:ok, attrs} = CombatLogFile.attrs_from_file(live_path, user.id)
    live = insert_combat_log_file!(attrs)
    File.write!(archive_path, "X" <> content)
    assert {:ok, nil} = CombatLogReconciler.reconcile_archive_move(archive_path, user.id)
    File.write!(archive_path, content)
    File.rm!(live_path)
    assert {:ok, %CombatLogFile{} = archived} = CombatLogReconciler.reconcile_missing_file(live)
    assert archived.id == live.id
    assert archived.head_sha256 == sha256(content)
  end

  test "sync refreshes a growing provisional head and freezes a full head", %{
    dir: dir,
    user: user
  } do
    path = Path.join(dir, "WoWCombatLog-071926_110643.txt")
    File.write!(path, "")
    {:ok, %{file: empty}} = Importer.import_log(path, user.id)
    content = File.read!("test/fixtures/fingerprint/retail-boundaries.txt")
    File.write!(path, content)
    {:ok, %{file: short}} = Importer.sync_log(empty)
    assert short.head_sha256 == sha256(content)
    assert short.head_bytes == byte_size(content)
    File.write!(path, content <> String.duplicate("\n", 5000))
    {:ok, %{file: full}} = Importer.sync_log(short)
    expected = sha256(binary_part(File.read!(path), 0, 4096))
    assert full.head_sha256 == expected
    assert full.head_bytes == 4096
    original = Repo.one!(WeGoNext.Gold.DimEncounter)
    File.write!(path, "tail\n", [:append])
    {:ok, %{file: grown}} = Importer.sync_log(full)
    assert grown.head_sha256 == expected

    {:ok, %{medallion_results: [{:ok, result}]}} =
      Importer.import_log(path, user.id, force_reimport: true)

    assert result.dim_encounter_id == original.id
    assert Repo.aggregate(WeGoNext.Gold.DimEncounter, :count) == 1
  end

  @tag capture_log: true
  test "legacy empty repair and force reimport refresh the original gold pull", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    path = Path.join(dir, "WoWCombatLog-071926_110643.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-071926_110643.txt")
    File.cp!("test/fixtures/fingerprint/retail-boundaries.txt", path)
    File.write!(path, String.duplicate("\n", 5000), [:append])
    {:ok, %{file: file, new_encounters: 1}} = Importer.import_log(path, user.id)
    dim = Repo.one!(WeGoNext.Gold.DimEncounter)
    empty_hash = sha256("")

    legacy =
      file
      |> Ecto.Changeset.change(
        head_sha256: empty_hash,
        head_bytes: nil,
        file_size: File.stat!(path).size
      )
      |> Repo.update!()

    legacy_key =
      WeGoNext.Mirror.Keys.source_encounter_key(%{dim | source_head_sha256: empty_hash})

    dim =
      dim
      |> Ecto.Changeset.change(
        source_head_sha256: empty_hash,
        source_encounter_key: legacy_key,
        silver_death_derivation_version: 0,
        wipe_cause_derivation_version: 0,
        failure_derivation_version: 0
      )
      |> Repo.update!()

    File.rename!(path, archive_path)
    assert {:ok, %CombatLogFile{} = archived} = CombatLogReconciler.reconcile_missing_file(legacy)

    assert {:ok, %{new_encounters: 1, medallion_results: [{:ok, result}]}} =
             Importer.import_log(archived.file_path, user.id, force_reimport: true)

    assert result.dim_encounter_id == dim.id
    assert Repo.aggregate(WeGoNext.Gold.DimEncounter, :count) == 1
    updated = Repo.get!(WeGoNext.Gold.DimEncounter, dim.id)
    assert updated.source_encounter_key == dim.source_encounter_key

    assert updated.silver_death_derivation_version ==
             WeGoNext.Silver.DeathDerivation.current_version()

    assert updated.wipe_cause_derivation_version == WeGoNext.Gold.FactWipeCause.current_version()

    assert updated.failure_derivation_version ==
             WeGoNext.Gold.FactFailure.Derivation.current_version()
  end

  test "full heads reject archives differing anywhere inside the window", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    path = Path.join(dir, "WoWCombatLog-071926_110643.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-071926_110643.txt")
    content = String.duplicate("x", 4096)
    File.write!(path, content)
    {:ok, attrs} = CombatLogFile.attrs_from_file(path, user.id)
    live = insert_combat_log_file!(attrs)
    File.rm!(path)
    File.write!(archive_path, String.duplicate("x", 4095) <> "y" <> "tail")
    assert {:ok, nil} = CombatLogReconciler.reconcile_missing_file(live)
    File.write!(archive_path, content <> "tail")
    assert {:ok, %CombatLogFile{id: id}} = CombatLogReconciler.reconcile_missing_file(live)
    assert id == live.id
  end

  test "discovery backfills a missing hash with its sample length", %{
    dir: dir,
    archive_dir: archive_dir,
    user: user
  } do
    path = Path.join(dir, "WoWCombatLog-071926_110643.txt")
    archive_path = Path.join(archive_dir, "Archive-WoWCombatLog-071926_110643.txt")
    content = File.read!("test/fixtures/fingerprint/retail-boundaries.txt")
    File.write!(path, binary_part(content, 0, 106))
    live = insert_combat_log_file!(%{file_path: path, user_id: user.id, file_size: 106})
    assert {:ok, [_]} = Accounts.list_combat_logs(user)
    File.write!(path, content)
    File.rename!(path, archive_path)

    assert {:ok, %CombatLogFile{id: id}} =
             CombatLogReconciler.reconcile_missing_file(Repo.get!(CombatLogFile, live.id))

    assert id == live.id
  end

  defp insert_combat_log_file!(attrs) do
    attrs =
      Map.merge(
        %{
          file_size: 0,
          file_mtime: DateTime.utc_now() |> DateTime.truncate(:second),
          last_parsed_byte: 0
        },
        attrs
      )

    %CombatLogFile{}
    |> CombatLogFile.changeset(attrs)
    |> Repo.insert!()
  end

  defp sha256(data) do
    :sha256
    |> :crypto.hash(data)
    |> Base.encode16(case: :lower)
  end
end
