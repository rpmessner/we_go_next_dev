defmodule WeGoNext.TonightTest do
  use WeGoNext.DataCase, async: false
  alias WeGoNext.{Accounts, CombatLogFile, Freshness, Repo, Tonight}
  alias WeGoNext.Gold.{DimEncounter, FactWipeCause}
  alias WeGoNext.Encounters.Encounter
  alias WeGoNext.Silver.Death

  test "uncatalogued Forever blows show by name, repeats require distinct wipes, resets vanish" do
    user = Accounts.get_or_create_default_user()
    file = Repo.insert!(%CombatLogFile{file_path: "/_forever_/Logs/test.txt", user_id: user.id})
    a = pull(file, 0, 100_000)
    b = pull(file, 1000, 100_000)
    pull(file, 2000, 9999)
    add_deaths(a, 2)
    assert %{cards: [_, _], repeating: []} = Tonight.load(file)
    add_deaths(b, 1)
    page = Tonight.load(file)

    assert [
             %{
               encounter_name: "Forever Boss",
               blows: [%{spell_name: "Uncatalogued Forever Venom", pulls: 2}]
             }
           ] = page.repeating

    assert Enum.all?(page.cards, &(&1.phase == :ready))
    assert hd(page.cards).first_death.player_name == "Longplayer-Forever"
    assert hd(page.cards).top_blow.spell_name == "Uncatalogued Forever Venom"
    Repo.update_all(DimEncounter, set: [failure_derivation_version: nil])
    assert Enum.all?(Tonight.load(file).cards, &(&1.phase == :stale))
    assert Tonight.load(file).repeating == []
  end

  test "the same blow once on different bosses never counts as recurring" do
    user = Accounts.get_or_create_default_user()

    file =
      Repo.insert!(%CombatLogFile{file_path: "/_forever_/Logs/two-bosses.txt", user_id: user.id})

    a = pull(file, 0, 100_000)
    b = pull(file, 1000, 100_000)
    Repo.update!(Ecto.Changeset.change(b, wow_encounter_id: "8888", name: "Other Boss"))
    add_deaths(a, 2)
    add_deaths(b, 1)
    assert Tonight.load(file).repeating == []
  end

  test "night best includes earlier and later wipes only at the same difficulty" do
    user = Accounts.get_or_create_default_user()
    file = Repo.insert!(%CombatLogFile{file_path: "/_forever_/Logs/health.txt", user_id: user.id})

    for {hp, index, difficulty} <- [{50, 0, 15}, {10, 1000, 15}, {30, 2000, 15}, {5, 3000, 16}] do
      dim = pull(file, index, 100_000)
      Repo.update!(Ecto.Changeset.change(dim, difficulty_id: difficulty))

      Repo.insert!(%WeGoNext.Silver.BossHealth{
        encounter_dim_id: dim.id,
        unit_guid: "Creature-boss",
        max_hp: 100,
        last_hp: hp,
        last_observed_ms: 99_000
      })
    end

    pull(file, 4000, 100_000)
    [first, best, later, mythic, unknown] = Tonight.load(file).cards
    assert {first.boss_remaining, first.night_best, first.best_pull} == {50.0, 10.0, false}
    assert {best.boss_remaining, best.night_best, best.best_pull} == {10.0, 10.0, true}
    assert later.night_best == 10.0
    assert mythic.night_best == 5.0
    assert unknown.boss_remaining == nil
    refute unknown.best_pull
  end

  test "a fast kill is not a short reset" do
    user = Accounts.get_or_create_default_user()

    file =
      Repo.insert!(%CombatLogFile{file_path: "/_forever_/Logs/fast-kill.txt", user_id: user.id})

    dim = pull(file, 0, 9999)
    Repo.update!(Ecto.Changeset.change(dim, success: true))
    Repo.update_all(Encounter, set: [success: true])
    assert [%{outcome: "Kill", phase: :ready}] = Tonight.load(file).cards
  end

  defp pull(file, start_byte, duration) do
    time = DateTime.add(~U[2026-09-06 10:00:00.000000Z], start_byte, :second)

    Repo.insert!(%Encounter{
      combat_log_file_id: file.id,
      wow_encounter_id: "9999",
      name: "Forever Boss",
      start_byte: start_byte,
      end_byte: start_byte + 100,
      start_time: time,
      end_time: DateTime.add(time, duration, :millisecond),
      success: false,
      fight_time_ms: duration,
      medallion_state: "complete"
    })

    dim =
      %DimEncounter{}
      |> DimEncounter.changeset(%{
        source_file_path: file.file_path,
        wow_encounter_id: "9999",
        name: "Forever Boss",
        start_byte: start_byte,
        end_byte: start_byte + 100,
        start_time: time,
        success: false,
        fight_time_ms: duration
      })
      |> Repo.insert!()

    dim
    |> Ecto.Changeset.change(
      Map.take(
        Freshness.current_versions(),
        [
          :silver_death_derivation_version,
          :silver_boss_health_derivation_version,
          :failure_derivation_version,
          :wipe_cause_derivation_version
        ]
      )
    )
    |> Repo.update!()
  end

  defp add_deaths(dim, count) do
    for rank <- 1..count do
      Repo.insert!(%FactWipeCause{
        encounter_dim_id: dim.id,
        rank: rank,
        player_guid: "Player-#{rank}",
        player_name: "Longplayer-Forever",
        died_at_ms_into_fight: rank * 1000,
        killing_blow_spell_id: 999,
        killing_blow_spell_name: "Uncatalogued Forever Venom",
        derivation_version: 1,
        rebuilt_at: DateTime.utc_now()
      })

      Repo.insert!(%Death{
        encounter_dim_id: dim.id,
        target_guid: "Player-#{rank}",
        died_at_ms_into_fight: rank * 1000,
        killing_blow_spell_id: 999,
        damage_recap: [%{"spell_name" => "Uncatalogued Forever Venom"}]
      })
    end
  end
end
