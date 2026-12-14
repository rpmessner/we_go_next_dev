defmodule WeGoNext.Documents.MechanicRowsTest do
  use WeGoNext.DataCase, async: false

  alias WeGoNext.{CombatLogParser, Repo, Silver}
  alias WeGoNext.Documents.EncounterDocument
  alias WeGoNext.Gold.{DimEncounter, EncounterDetail, ObservedMechanics}

  # Real selected-event slice; independent totals in raid_catalog_expected.json.
  setup do
    path = Path.expand("../../fixtures/raid_catalog_435.txt", __DIR__)

    encounter =
      %DimEncounter{}
      |> DimEncounter.changeset(%{
        source_file_path: path,
        source_encounter_key: "raid-catalog-435",
        wow_encounter_id: "3379",
        name: "Nymrissa Wavecaller",
        start_time: ~U[2026-09-06 15:03:00.375000Z],
        difficulty_id: 15,
        difficulty_name: "Heroic",
        group_size: 21,
        instance_id: "2987"
      })
      |> Repo.insert!()

    {:ok, events} =
      CombatLogParser.parse_events(path, 0, File.stat!(path).size, "9/6/2026 11:03:00.375-4")

    {:ok, _} = Silver.project_and_persist(encounter, events: events)
    {:ok, document} = EncounterDocument.encode(encounter.id)
    %{id: encounter.id, document: Jason.decode!(Jason.encode!(document))}
  end

  test "Nymrissa damage carries catalog classification without synced criteria", %{
    id: id,
    document: doc
  } do
    {:ok, detail} = EncounterDetail.get(id)
    row = Enum.find(detail.pull_review.damage_taken_spells, &(&1.spell_id == 1_258_677))
    assert %{key: :avoidable, actionability: :actionable} = row[:classification]
    rows = doc["pull_review"]["damage_taken_spells"]
    assert Enum.find(rows, &(&1["spell_id"] == 1_258_677))["classification"]["key"] == "avoidable"

    assert Enum.find(rows, &(&1["spell_id"] == 1_260_843))["classification"]["actionability"] ==
             "unknown"
  end

  test "Nymrissa reports absent Iceblade Flurry separately from observed spells", %{
    id: id,
    document: doc
  } do
    {:ok, observations} = ObservedMechanics.for_encounter(id)
    assert observations.counts.observed_spells == 2
    assert length(observations[:missing_evidence] || []) == 4
    missing = doc["observed_mechanics"]["missing_evidence"]

    assert Enum.any?(
             missing,
             &(&1["spell_id"] == 1_282_945 and &1["spell_name"] == "Iceblade Flurry" and
                 &1["evidence_family"] == "damage_taken")
           )

    refute Enum.any?(missing, &(&1["spell_id"] in [1_258_677, 1_260_843]))
  end

  test "Nymrissa ranks three Whirlpools players by damage, not hits", %{id: id, document: doc} do
    {:ok, observations} = ObservedMechanics.for_encounter(id)
    row = Enum.find(observations.mechanics, &(&1.spell_id == 1_258_677))

    assert [%{total_damage: 1_099_346}, %{total_damage: 1_049_520}, %{total_damage: 569_598}] =
             row.observed[:top_players]

    encoded = Enum.find(doc["observed_mechanics"]["mechanics"], &(&1["spell_id"] == 1_258_677))

    assert [
             %{
               "player_name" => "Saveenó",
               "damage_hits" => 2,
               "total_damage" => 1_099_346,
               "debuff_applications" => 0
             },
             %{"damage_hits" => 3},
             %{"damage_hits" => 1}
           ] = encoded["observed"]["top_players"]
  end
end
