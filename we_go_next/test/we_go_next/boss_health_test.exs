defmodule WeGoNext.BossHealthTest do
  use ExUnit.Case, async: true
  alias WeGoNext.{CombatLogParser, Silver.Projector}

  test "pull-grain projection uses last hp, maximum hp and half-largest hostile units" do
    events = [
      hit("Creature-boss", 100, 100, 1),
      hit("Creature-add", 40, 49, 2),
      hit("Creature-twin", 40, 50, 3),
      hit("Creature-boss", 20, 100, 4)
    ]

    rows = Map.get(Projector.project(1, events), :boss_health, [])

    assert Enum.map(rows, &{&1.unit_guid, &1.last_hp, &1.max_hp, &1.last_observed_ms}) == [
             {"Creature-boss", 20, 100, 4000},
             {"Creature-twin", 40, 50, 3000}
           ]
  end

  test "missing, malformed, friendly and mismatched observations never fabricate boss health" do
    event = hit("Creature-boss", 20, 100, 1)

    invalid = [
      Map.drop(event, [:advanced_guid, :advanced_hp, :advanced_max_hp]),
      %{event | advanced_hp: -1},
      %{event | advanced_hp: 101},
      %{event | advanced_max_hp: 0},
      %{event | advanced_guid: "Creature-other"},
      %{event | target_flags: 0x511}
    ]

    assert Projector.project(1, invalid).boss_health == []
    assert WeGoNext.Silver.BossHealth.remaining([], false) == nil
    assert WeGoNext.Silver.BossHealth.remaining([], true) == 0.0
  end

  test "melee observes the hostile source, never borrows its target's identity" do
    event =
      hit("Player-A", 20, 100, 2)
      |> Map.merge(%{
        type: "SWING_DAMAGE",
        source_guid: "Creature-boss",
        source_name: "Boss",
        source_flags: 0xA48,
        advanced_guid: "Creature-boss"
      })

    assert [%{unit_guid: "Creature-boss", last_hp: 20}] =
             Projector.project(1, [event]).boss_health

    assert Projector.project(1, [%{event | advanced_guid: "Player-A"}]).boss_health == []
  end

  test "projection invariants hold over shuffled valid and invalid observation sequences" do
    :rand.seed(:exsss, {13, 12, 6})

    for _ <- 1..100 do
      # Last sample need not be the lowest: healing must not become a minimum.
      events = for time <- 1..20, do: hit("Creature-boss", :rand.uniform(100) - 1, 100, time)
      last_hp = List.last(events).advanced_hp
      rows = Projector.project(1, Enum.shuffle(events)).boss_health
      assert [%{max_hp: 100, last_hp: ^last_hp, last_observed_ms: 20_000}] = rows
      assert WeGoNext.Silver.BossHealth.remaining(rows, false) >= 0
      assert WeGoNext.Silver.BossHealth.remaining(rows, false) <= 100
      assert WeGoNext.Silver.BossHealth.remaining(rows, true) == 0.0
    end
  end

  defp hit(guid, hp, max_hp, time) do
    %{
      type: "SPELL_DAMAGE",
      target_guid: guid,
      target_name: guid,
      target_flags: 0xA48,
      source_guid: "Player-A",
      advanced_guid: guid,
      advanced_hp: hp,
      advanced_max_hp: max_hp,
      time_into_fight: time
    }
  end

  test "non-advanced logs retain an explicit unavailable health result" do
    path = Path.expand("../fixtures/boss_health_unavailable.txt", __DIR__)

    assert {:ok, events} =
             CombatLogParser.parse_events(
               path,
               0,
               File.stat!(path).size,
               "1/1/2026 10:00:01.000-5"
             )

    assert Enum.all?(events, &(Map.get(&1, :advanced_hp) == nil))
    assert Projector.project(1, events).boss_health == []
  end

  test "real Sept 6 advanced observations retain both Twin Fangs units" do
    path = Path.expand("../fixtures/boss_health_sept6.txt", __DIR__)

    assert {:ok, events} =
             CombatLogParser.parse_events(
               path,
               0,
               File.stat!(path).size,
               "9/6/2026 12:32:15.482-4"
             )

    observation = Enum.find(events, &(&1.type == "SPELL_DAMAGE" and &1.target_name == "Ithraz"))
    assert Map.get(observation, :advanced_guid) == observation.target_guid
    assert is_integer(Map.get(observation, :advanced_hp))
    assert Map.get(observation, :advanced_max_hp) == 646_553_825
  end
end
