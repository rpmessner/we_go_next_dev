alias WeGoNext.{Repo, Rules, CombatLogParser, Silver}
alias WeGoNext.Gold.{DimEncounter, RebuildEncounter, ObservedMechanics}
%{rows: [["we_go_next_preview_we_go_next_62744cce41ea"]]} = Repo.query!("SELECT current_database()")
path = Path.expand("test/fixtures/raid_catalog_435.txt")
key = "raid-catalog-435"
encounter = Repo.get_by(DimEncounter, source_encounter_key: key) ||
  (%DimEncounter{} |> DimEncounter.changeset(%{
    source_encounter_key: key, source_file_path: path, wow_encounter_id: "3379",
    name: "Nymrissa Wavecaller", difficulty_id: 15, difficulty_name: "Heroic", group_size: 21,
    instance_id: "2987", start_time: ~U[2026-09-06 15:03:00.375000Z], fight_time_ms: 228819
  }) |> Repo.insert!())
{:ok, events} = CombatLogParser.parse_events(path, 0, File.stat!(path).size, "9/6/2026 11:03:00.375-4")
{:ok, _} = Silver.project_and_persist(encounter, events: events)
{:ok, _} = Rules.sync_current_tier_rules()
{:ok, _} = RebuildEncounter.rebuild(encounter)
root = Path.join(Application.fetch_env!(:we_go_next, :documents_root), "encounters")
copy = Path.join(root, "background-demo.json")
doc = Path.join(root, key <> ".json") |> File.read!() |> Jason.decode!()
demo = doc |> Map.put("source_encounter_key", "background-demo") |> put_in(["encounter", "source_encounter_key"], "background-demo") |> put_in(["encounter", "name"], "Nymrissa · Simulated background label") |> put_in(["pull_review", "damage_taken_spells", Access.filter(&(&1["spell_id"] == 1260843)), "classification"], ObservedMechanics.classification(:unavoidable_background))
File.write!(copy, Jason.encode!(demo))
IO.puts(copy)
