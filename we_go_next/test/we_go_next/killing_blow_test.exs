defmodule WeGoNext.KillingBlowTest do
  use ExUnit.Case, async: true

  alias WeGoNext.Analyzers.DeathAnalyzer
  alias WeGoNext.Encounter
  alias WeGoNext.Silver.Projector

  # Archive-WoWCombatLog-060626_121700.txt, lines 280349..280390:
  # Pixen's Caustic Phlegm hit, trailing Fel Armor tick and UNIT_DIED.
  test "real lethal hit wins over a later self-tick, even when both have overkill" do
    events = real_events()
    assert_selection(events, 1_246_653)
  end

  test "without overkill, newest damage from someone else wins over trailing Fel Armor" do
    events = Enum.map(real_events(), &Map.put(&1, :overkill, 0))
    assert_selection(events, 1_246_653)
  end

  test "all-self recap falls back to newest event and empty recap gives no blow" do
    [hit, tick, death] = real_events()

    assert_selection(
      [%{hit | source_guid: tick.source_guid, overkill: 0}, %{tick | overkill: 0}, death],
      387_846
    )

    [silver] = Projector.project(42, [death]).death
    [legacy] = DeathAnalyzer.analyze(%Encounter{events: [death]})
    assert silver.killing_blow_spell_id == nil
    assert legacy.killing_blow == nil
  end

  # Dev silver.death recap, encounter 155 (Pixen), newest first: positive
  # overkill on hits seconds apart while alive, and on Fel Armor self-ticks.
  # Consume 65 ms before death is the blow, not the older Caustic Phlegm.
  test "newest external overkill wins over older overkill hits and self-ticks" do
    self_guid = "Player-1175-0FF05A1A"

    recap = [
      %{"spell_id" => 387_846, "source_guid" => self_guid, "amount" => 144, "overkill" => 160},
      %{
        "spell_id" => 1_273_112,
        "source_guid" => "Creature-Boss",
        "amount" => 129_895,
        "overkill" => 172_278
      },
      %{"spell_id" => 387_846, "source_guid" => self_guid, "amount" => 117, "overkill" => 130},
      %{
        "spell_id" => 1_246_653,
        "source_guid" => "Creature-Boss",
        "amount" => 24_161,
        "overkill" => 31_009
      }
    ]

    assert %{"spell_id" => 1_273_112} = WeGoNext.KillingBlow.select(recap, self_guid)
  end

  test "external overkill wins over a self-tick at an equal timestamp" do
    [hit, tick, death] = real_events()

    assert_selection(
      [hit, %{tick | timestamp: hit.timestamp, time_into_fight: hit.time_into_fight}, death],
      1_246_653
    )
  end

  test "selection properties over every short recap of self/non-self and overkill states" do
    variants =
      for source <- ["Player-Self", "Creature-Boss", nil],
          overkill <- [nil, -1, 0, 1],
          do: %{"source_guid" => source, "overkill" => overkill}

    recaps =
      Enum.reduce(1..3, [[]], fn _, acc ->
        Enum.flat_map(acc, fn recap -> Enum.map(variants, &[&1 | recap]) end)
      end)

    for recap <- [[] | recaps] do
      selected = WeGoNext.KillingBlow.select(recap, "Player-Self")
      external = Enum.reject(recap, &(&1["source_guid"] == "Player-Self"))
      lethal = Enum.filter(external, &(is_number(&1["overkill"]) and &1["overkill"] > 0))

      expected =
        Enum.find(external, &(&1 in lethal)) || List.first(external) || List.first(recap)

      assert selected == expected
      assert recap == [] or selected in recap
      atoms = Enum.map(recap, &%{source_guid: &1["source_guid"], overkill: &1["overkill"]})
      atom_selected = WeGoNext.KillingBlow.select(atoms, "Player-Self")
      assert (atom_selected && atom_selected.overkill) == (selected && selected["overkill"])
    end
  end

  test "previous silver and embedded wipe-cause stamps are stale" do
    assert %{silver_deaths: :stale, wipe_cause: :stale} =
             WeGoNext.Freshness.classify(%{
               silver_death_derivation_version: 2,
               wipe_cause_derivation_version: 1
             })
  end

  defp assert_selection(events, spell) do
    [silver] = Projector.project(42, events).death
    [legacy] = DeathAnalyzer.analyze(%Encounter{events: events})
    assert silver.killing_blow_spell_id == spell
    assert legacy.killing_blow.ability_id == spell
    assert Enum.map(silver.damage_recap, & &1["spell_id"]) == [387_846, 1_246_653]
  end

  defp real_events do
    path = Path.expand("../fixtures/killing_blow_real_slice.txt", __DIR__)

    {:ok, events} =
      WeGoNext.CombatLogParser.parse_events(
        path,
        0,
        File.stat!(path).size,
        "6/6/2026 12:33:01.785-4"
      )

    events
  end
end
