defmodule WeGoNextWeb.Features.TonightTest do
  use WeGoNextWeb.FeatureCase, async: false
  alias WeGoNext.{Accounts, FileWatcher, Importer}
  alias WeGoNext.Gold.{DimEncounter, FactWipeCause}
  alias WeGoNext.Integration.Pages.TonightPage, as: Page

  @tag timeout: 120_000
  feature "Tonight follows a live replay and displays every card state without overflow", %{
    session: session
  } do
    session = session |> Page.desktop() |> Page.navigate() |> Page.screenshot("no-log")
    fixture = File.read!(Path.expand("../fixtures/tonight_sept6.txt", __DIR__))
    [first, rest] = String.split(fixture, "\n", parts: 2)
    dir = Path.join(System.tmp_dir!(), "tonight-feature-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    path = Path.join(dir, "WoWCombatLog-090626_103607.txt")
    File.write!(path, "")

    on_exit(fn ->
      WeGoNext.FileWatcherCleanup.stop()
      File.rm_rf!(dir)
    end)

    user = Accounts.get_or_create_default_user()
    assert {:ok, %{file: file}} = Importer.import_log(path, user.id)
    assert :ok = FileWatcher.watch(file)

    session =
      session
      |> Page.navigate(file.id)
      |> Page.assert_text("Waiting for the first pull")
      |> Page.screenshot("waiting")

    File.write!(path, first <> "\n")
    assert {:ok, _} = Importer.sync_log(file)
    session = session |> Page.assert_phase(:in_progress) |> Page.screenshot("in-progress")
    File.write!(path, rest, [:append])
    assert {:ok, result} = Importer.sync_log(file)
    assert result.new_encounters == 18

    session =
      session
      |> Page.assert_cards(16)
      |> Page.assert_phase(:ready)
      |> Page.assert_text("Eternal Venom")
      |> Page.repeating()
      |> Page.screenshot("per-boss-desktop")
      |> Page.mobile()
      |> Page.repeating()
      |> Page.screenshot("per-boss-mobile")
      |> Page.desktop()
      |> Page.expand_first_repeats()

    facts_before_refresh = Repo.all(FactWipeCause)
    Repo.update_all(FactWipeCause, set: [player_name: "Refresh marker"])
    broadcast({:encounters_loaded, 0})

    session =
      session
      |> Page.assert_text("Refresh marker")
      |> Page.assert_first_expanded()
      |> Page.repeating()
      |> Page.screenshot("per-boss-expanded-desktop")
      |> Page.mobile()
      |> Page.repeating()
      |> Page.screenshot("per-boss-expanded-mobile")
      |> Page.collapse_first_repeats()

    Enum.each(facts_before_refresh, fn row ->
      Repo.update!(force_change(change(row), :player_name, row.player_name))
    end)

    broadcast({:encounters_loaded, 0})

    session =
      session
      |> Page.desktop()
      |> Page.health_card("50.2% remaining")
      |> Page.screenshot("health-desktop")
      |> Page.mobile()
      |> Page.health_card("50.2% remaining")
      |> Page.screenshot("health-mobile")
      |> Page.desktop()
      |> Page.health_card("7.0% remaining")
      |> Page.screenshot("best-desktop")
      |> Page.mobile()
      |> Page.health_card("7.0% remaining")
      |> Page.screenshot("best-mobile")
      |> Page.desktop()
      |> Page.health_card("0.0% remaining")
      |> Page.screenshot("kill-desktop")
      |> Page.mobile()
      |> Page.health_card("0.0% remaining")
      |> Page.screenshot("kill-mobile")
      |> Page.desktop()

    # Long real-data fields, not a separate palette or redesigned preview.
    long_player = String.duplicate("Longplayer", 12) <> "-Forever"
    long_spell = String.duplicate("UncataloguedVenom", 14)
    Repo.update_all(FactWipeCause, set: [player_name: long_player])
    Repo.update_all(WeGoNext.Silver.Death, set: [damage_recap: [%{"spell_name" => long_spell}]])
    broadcast({:encounters_loaded, 0})

    session =
      session
      |> Page.assert_text(long_player)
      |> Page.screenshot("long-names-desktop")
      |> Page.mobile()
      |> Page.screenshot("long-names-mobile")
      |> Page.assert_phase(:ready)
      |> Page.screenshot("long-names-mobile-card")
      |> Page.desktop()

    meta = %{start_byte: 9_999_999, name: "Next pull · Forever"}
    broadcast({:pull_pipeline, file.id, :encounter_end, meta})
    session = session |> Page.assert_phase(:importing) |> Page.screenshot("importing")
    broadcast({:pull_pipeline, file.id, :imported, meta})
    session = session |> Page.assert_phase(:projecting) |> Page.screenshot("projecting")
    broadcast({:pull_pipeline, file.id, :projected, meta})
    session = session |> Page.assert_phase(:building_gold) |> Page.screenshot("building-gold")
    broadcast({:pull_pipeline, file.id, :built, meta})
    session = session |> Page.assert_phase(:checking) |> Page.screenshot("checking")

    broadcast(
      {:pull_pipeline, file.id, :check_failed,
       Map.put(meta, :error, "Check could not read the wipe summary")}
    )

    session = session |> Page.assert_phase(:ready_partial) |> Page.screenshot("partial")

    meta = %{
      start_byte: 9_999_998,
      name: "Failed pull · Forever",
      error: "Projection failed: missing combat-log evidence"
    }

    broadcast({:pull_pipeline, file.id, :encounter_end, meta})
    broadcast({:pull_pipeline, file.id, :step_failed, meta})

    session =
      session
      |> Page.assert_phase(:failed)
      |> Page.assert_text(meta.error)
      |> Page.screenshot("failed")

    Repo.update_all(DimEncounter, set: [failure_derivation_version: nil])
    broadcast(:rules_changed)

    session =
      session
      |> Page.assert_phase(:stale)
      |> Page.screenshot("stale-desktop")
      |> Page.mobile()
      |> Page.assert_phase(:stale)
      |> Page.screenshot("stale-mobile")

    assert :ok = FileWatcher.stop_watching()
    session |> Page.assert_text("Not watching this log")
  end

  feature "non-advanced health stays unavailable", %{session: session} do
    user = Accounts.get_or_create_default_user()
    fixture = Path.expand("../fixtures/boss_health_unavailable.txt", __DIR__)
    assert {:ok, %{file: file}} = Importer.import_log(fixture, user.id)

    session
    |> Page.desktop()
    |> Page.navigate(file.id)
    |> Page.assert_phase(:ready)
    |> Page.health_card("Boss health unavailable")
    |> Page.screenshot("unavailable-desktop")
    |> Page.mobile()
    |> Page.health_card("Boss health unavailable")
    |> Page.screenshot("unavailable-mobile")
  end

  defp broadcast(event) do
    topic = if match?({:encounters_loaded, _}, event), do: "encounters", else: "pull_pipeline"
    Phoenix.PubSub.broadcast(WeGoNext.PubSub, topic, event)
  end
end
