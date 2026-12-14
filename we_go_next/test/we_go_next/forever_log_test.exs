defmodule WeGoNext.ForeverLogTest do
  use ExUnit.Case, async: true

  alias WeGoNext.CombatLogParser

  # WoWCombatLog-121326_220536.txt lines 1–2 and 1180–1262, normalized to LF.
  # Keep the killing Earth Shock (+2 ms) and boss death (+10 ms) outside END.
  @log Path.expand("../fixtures/forever_ragefire_chasm.txt", __DIR__)
  @player "Player-6936-00683A3E"
  @boss "Creature-0-7054-389-95503-11520-00001F5C8B"

  test "isolates Taragaman from surrounding events and reads Forever combatant and advanced damage fields" do
    assert {:ok, [pull], _} = CombatLogParser.scan_boundaries(@log, 0)

    assert %{
             boundary_type: :encounter,
             wow_encounter_id: "2733",
             difficulty_id: 1,
             group_size: 5,
             instance_id: "389",
             start_timestamp: "12/13/2026 22:12:49.724-5",
             end_timestamp: "12/13/2026 22:13:03.423-5",
             success: true,
             fight_time_ms: 13_692
           } = pull

    assert {:ok, events} =
             CombatLogParser.parse_events(
               @log,
               pull.start_byte,
               pull.end_byte,
               pull.start_timestamp
             )

    assert length(events) == 77
    assert [combatant, flame_shock | _] = events

    assert %{
             type: "COMBATANT_INFO",
             source_guid: @player,
             extra: %{spec_id: 1489, talents: talents}
           } = combatant

    assert length(talents) == 10
    assert hd(talents) == [104_756, 129_416, 4]

    assert %{
             type: "SPELL_DAMAGE",
             target_guid: @boss,
             advanced_guid: @boss,
             advanced_hp: 2126,
             amount: 116
           } = flame_shock

    assert %{advanced_guid: @boss, advanced_hp: 1852, amount: 55} =
             Enum.find(events, &(&1.type == "SWING_DAMAGE" and &1.source_guid == @boss))
  end
end
