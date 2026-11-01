defmodule WeGoNext.BossHealthReplayTest do
  use WeGoNext.DataCase, async: false
  import Ecto.Query
  alias WeGoNext.{Accounts, Importer, Repo, Tonight}
  alias WeGoNext.Gold.DimEncounter
  alias WeGoNext.Silver.BossHealth

  @tag timeout: 120_000
  test "Sept 6 pulls agree with independent full-log CSV oracle, including both Twin Fangs" do
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    path = Path.expand("../fixtures/boss_health_sept6.txt", __DIR__)
    assert {:ok, result} = Importer.import_log(path, Accounts.get_or_create_default_user().id)
    assert result.new_encounters == 18
    assert Enum.all?(result.medallion_results, &match?({:ok, _}, &1))

    expected =
      Jason.decode!(File.read!(Path.expand("../fixtures/boss_health_sept6_oracle.json", __DIR__)))

    dims = Repo.all(from(d in DimEncounter, order_by: d.start_byte))

    for {dim, oracle} <- Enum.zip(dims, expected) do
      rows = Repo.all(from(b in BossHealth, where: b.encounter_dim_id == ^dim.id))

      assert Enum.sort(Enum.map(rows, &{&1.unit_guid, &1.last_hp, &1.max_hp})) ==
               Enum.sort(Enum.map(oracle["bosses"], &{&1["guid"], &1["hp"], &1["max_hp"]}))

      assert dim.silver_boss_health_derivation_version == BossHealth.current_version()

      unless dim.success do
        actual = BossHealth.remaining(rows, false)

        if oracle["remaining"],
          do: assert_in_delta(actual, oracle["remaining"] * 100, 0.000001),
          else: assert(is_nil(actual))
      end
    end

    cards = Tonight.load(result.file).cards
    twin_wipes = Enum.filter(cards, &(&1.name == "The Twin Fangs" and &1.outcome == "Wipe"))
    assert length(twin_wipes) == 7
    assert_in_delta Map.get(hd(twin_wipes), :boss_remaining, -1), 50.19907801179585, 0.000001
    assert Enum.all?(twin_wipes, &(abs(&1.night_best - 6.963725641867481) < 0.000001))
    assert Enum.map(Enum.filter(twin_wipes, & &1.best_pull), & &1.number) == [13]
    assert List.last(cards).boss_remaining == 0.0

    # A gold rebuild cannot turn missing silver into current health.
    Repo.update_all(DimEncounter, set: [silver_boss_health_derivation_version: nil])
    assert Enum.all?(Tonight.load(result.file).cards, &(&1.phase == :stale))
  end

  test "reprojection replaces removed candidates and stamps an empty pull" do
    dim = Repo.insert!(%DimEncounter{name: "Forever Boss", wow_encounter_id: "9999"})

    Repo.insert!(%BossHealth{
      encounter_dim_id: dim.id,
      unit_guid: "Creature-old",
      max_hp: 100,
      last_hp: 20,
      last_observed_ms: 1000
    })

    assert {:ok, %{counts: %{boss_health: 0}}} =
             WeGoNext.Silver.project_and_persist(dim, events: [])

    assert Repo.all(BossHealth) == []

    assert Repo.get!(DimEncounter, dim.id).silver_boss_health_derivation_version ==
             BossHealth.current_version()
  end
end
