defmodule WeGoNext.Analysis.DiscoveryTest do
  use WeGoNext.DataCase, async: false

  alias WeGoNext.{CombatLogFile, Repo}
  alias WeGoNext.Analysis.Tools.Discovery
  alias WeGoNext.Encounters.Encounter
  alias WeGoNext.Gold.{DimEncounter, DimMechanicCriterion}
  alias WeGoNext.Silver.{DamageTakenEvent, Death}

  setup do
    user = Repo.insert!(%WeGoNext.Accounts.User{name: "discovery"})
    log = Repo.insert!(%CombatLogFile{user_id: user.id, file_path: "/missing-discovery.txt"})

    session =
      Repo.insert!(%WeGoNext.Analysis.Session{
        combat_log_file_id: log.id,
        started_at: DateTime.utc_now()
      })

    {:ok, log: log, session: session}
  end

  test "ranks untracked spells with recurrence, distinct players and killing blows", ctx do
    a = pull(ctx.log, 0)
    b = pull(ctx.log, 1)

    for {dim, spell, guid, amount, index} <- [
          {a, 10, "Player-a", 40, 0},
          {a, 10, "Player-a", 60, 1},
          {a, 10, "Player-b", 50, 2},
          {b, 10, "Player-a", 100, 0},
          {a, 20, "Player-a", 500, 3},
          {a, 30, "Player-a", 1, 4}
        ],
        do: hit(dim, spell, guid, amount, index)

    Repo.insert!(
      DimMechanicCriterion.changeset(%DimMechanicCriterion{}, %{
        spell_id: 20,
        spell_name: "Known",
        mechanic_type: "avoidable",
        boss_encounter_id: "3421",
        threshold: %{"max_hits" => 0}
      })
    )

    Repo.insert!(%Death{
      encounter_dim_id: a.id,
      target_guid: "Player-a",
      died_at_ms_into_fight: 4000,
      killing_blow_spell_id: 10
    })

    assert {:ok, page} = Discovery.run(%{"pulls" => [a.id, b.id]}, ctx.session)
    assert [first, second, third] = page.data
    assert first.spell_id == 10
    assert first.total_damage == 250
    assert first.hits == 4
    assert first.players_hit == 2
    assert first.pull_count == 2
    assert first.scope_pull_count == 2
    assert first.killing_blows == 1
    assert second.spell_id == 10
    assert third.spell_id == 30
    assert first.st_share == nil
    assert hd(page.evidence).bronze_status == "unavailable"
    assert hd(page.evidence).pull_id == a.id
    assert hd(page.evidence).first_hit_ms == 1000
    assert hd(page.evidence).last_hit_ms == 1002
    assert {:ok, night} = Discovery.run(%{}, ctx.session)
    assert night == page
  end

  test "Sept 6 observations show all players every pull for Fumes and Venom, sparse Spit", ctx do
    path = Path.expand("../../fixtures/analysis_discovery_sept6.txt", __DIR__)

    expected =
      Path.expand("../../fixtures/analysis_discovery_sept6_expected.json", __DIR__)
      |> File.read!()
      |> Jason.decode!()

    ctx = %{ctx | log: Repo.update!(Ecto.Changeset.change(ctx.log, file_path: path))}
    {:ok, boundaries, _} = WeGoNext.CombatLogParser.scan_boundaries(path, 0)

    dims =
      for {boundary, index} <- Enum.with_index(boundaries) do
        {:ok, events} =
          WeGoNext.CombatLogParser.parse_events(
            path,
            boundary.start_byte,
            boundary.end_byte,
            boundary.start_timestamp
          )

        [_, hour] = String.split(boundary.start_timestamp, " ", parts: 2)

        {:ok, start, _} =
          DateTime.from_iso8601("2026-09-06T" <> String.replace_suffix(hour, "-4", "000-04:00"))

        dim =
          pull(ctx.log, index, %{
            start_byte: boundary.start_byte,
            end_byte: boundary.end_byte,
            start_time: start
          })

        projection = WeGoNext.Silver.Projector.project(dim.id, events)

        for attrs <- projection.damage_taken_event,
            do: Repo.insert!(DamageTakenEvent.changeset(%DamageTakenEvent{}, attrs))

        for attrs <- projection.player_info,
            do:
              Repo.insert!(
                WeGoNext.Silver.PlayerInfo.changeset(%WeGoNext.Silver.PlayerInfo{}, attrs)
              )

        dim
      end

    Repo.insert!(
      DimMechanicCriterion.changeset(%DimMechanicCriterion{}, %{
        spell_id: 1_306_876,
        spell_name: "Corrosive Eruption",
        mechanic_type: "avoidable",
        boss_encounter_id: "3421",
        threshold: %{"max_hits" => 0}
      })
    )

    assert {:ok, page} = Discovery.run(%{}, ctx.session)
    {rows, evidence} = drain(%{}, ctx.session, page)
    assert length(dims) == 8

    assert Enum.uniq(Enum.map(rows, & &1.spell_id)) |> Enum.sort() == [
             1_290_480,
             1_293_295,
             1_294_976
           ]

    for row <- rows do
      oracle = expected[Integer.to_string(row.spell_id)]
      assert row.total_damage == oracle["damage"]
      assert row.hits == oracle["hits"]
      assert row.players_hit == oracle["players"]
      assert row.pull_count == 8
      assert row.bronze_complete
    end

    for spell <- [1_294_976, 1_290_480] do
      assert Enum.count(
               evidence,
               &(&1.spell_id == spell and &1.players_hit == 23 and &1.roster_players == 23)
             ) == 8
    end

    assert Enum.all?(Enum.filter(rows, &(&1.spell_id == 1_294_976)), &(&1.aoe_share == 1.0))
    assert Enum.all?(Enum.filter(rows, &(&1.spell_id == 1_290_480)), &(&1.st_share == 1.0))

    assert Enum.all?(
             Enum.filter(evidence, &(&1.spell_id == 1_293_295)),
             &(&1.hit_cluster_targets.max <= 3)
           )
  end

  test "silver/bronze mismatch does not claim complete evidence", ctx do
    path = Path.expand("../../fixtures/raid_catalog_445.txt", __DIR__)
    log = Repo.update!(Ecto.Changeset.change(ctx.log, file_path: path))
    dim = pull(log, 0, %{end_byte: File.stat!(path).size})
    hit(dim, 10, "Player-a", 100, 0)
    assert {:ok, page} = Discovery.run(%{}, ctx.session)
    assert [row] = page.data
    refute row.bronze_complete
    assert hd(page.evidence).bronze_status == "silver_bronze_mismatch"
    assert row.st_share == nil
  end

  test "night filter stays within the session log and cursor scope", ctx do
    first = pull(ctx.log, 0)
    second = pull(ctx.log, 1, %{start_time: ~U[2026-09-07 16:32:15.482000Z]})
    hit(first, 10, "Player-a", 100, 0)
    hit(second, 10, "Player-b", 200, 0)
    assert {:ok, page} = Discovery.run(%{"night" => "2026-09-06"}, ctx.session)
    assert [%{pull_id: id, total_damage: 100, scope_pull_count: 1}] = page.data
    assert id == first.id
  end

  test "catalog coverage respects boss, inherited difficulty, windows and linked spells", ctx do
    dim = pull(ctx.log, 0)
    for spell <- 1..10, do: hit(dim, spell, "Player-a", 10, spell)

    for {spell, attrs} <- [
          {1, %{}},
          {2, %{active: false}},
          {3, %{boss_encounter_id: "999"}},
          {4, %{difficulty_id: 16}},
          {5, %{difficulty_id: 14}},
          {6, %{valid_from: dim.start_time}},
          {7, %{valid_until: dim.start_time}},
          {8, %{valid_from: DateTime.add(dim.start_time, 1)}},
          {100, %{threshold: %{"impact_spell_ids" => [9], "hit_debuff_spell_ids" => [10]}}}
        ] do
      Repo.insert!(
        struct(
          DimMechanicCriterion,
          Map.merge(
            %{
              criterion_key: "discovery-#{spell}",
              spell_id: spell,
              spell_name: "Known",
              mechanic_type: "avoidable",
              boss_encounter_id: "3421"
            },
            attrs
          )
        )
      )
    end

    assert {:ok, page} = Discovery.run(%{"pulls" => [dim.id]}, ctx.session)
    assert Enum.map(page.data, & &1.spell_id) == [2, 3, 4, 7, 8]
  end

  test "pagination is lossless, bounded and tied to scope; executor records the read", ctx do
    dim = pull(ctx.log, 0)
    for spell <- 1..60, do: hit(dim, spell, "Player-a", spell, spell)
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    args = %{"pulls" => [dim.id]}
    assert {:ok, first} = Discovery.run(args, ctx.session)
    assert first.truncated
    {rows, evidence} = drain(args, ctx.session, first)
    assert length(rows) == 60
    assert length(evidence) == 60
    assert Enum.map(rows, & &1.spell_id) == Enum.to_list(60..1//-1)
    assert {:error, _} = Discovery.run(%{"cursor" => first.next_cursor}, ctx.session)

    assert {:error, _} =
             Discovery.run(Map.put(args, "cursor", first.next_cursor), %{
               ctx.session
               | id: Ecto.UUID.generate()
             })

    foreign =
      Repo.insert!(%DimEncounter{
        source_file_path: "/foreign-discovery.txt",
        start_byte: 0,
        wow_encounter_id: "999",
        name: "Foreign"
      })

    assert {:error, _} = Discovery.run(%{"pulls" => [foreign.id]}, ctx.session)

    assert {:ok, result} =
             WeGoNext.Analysis.call_tool("discovery", Map.put(args, "session_id", ctx.session.id))

    assert result.data == first.data
    assert result.evidence == first.evidence

    call =
      Repo.get_by!(WeGoNext.Analysis.ToolCall, session_id: ctx.session.id)

    assert call.tool == "discovery"
    assert call.result_size <= 8192
    assert call.result["data"] |> hd() |> Map.fetch!("spell_id") == 60
  end

  test "cast sparsity uses milliseconds, same source, and unique cast matches" do
    path =
      Path.join(System.tmp_dir!(), "discovery-casts-#{System.unique_integer([:positive])}.txt")

    on_exit(fn -> File.rm(path) end)

    raw =
      Path.expand("../../fixtures/raid_catalog_445.txt", __DIR__)
      |> File.stream!()
      |> Enum.find(&String.contains?(&1, ",1293295,\"Corrosive Spit\""))

    [_, payload] = String.split(raw, "  ", parts: 2)
    [_, source, source_name, flags, raid_flags | _] = String.split(payload, ",")

    prefix =
      "#{source},#{source_name},#{flags},#{raid_flags},0000000000000000,nil,0x0,0x0,1293295,\"Corrosive Spit\",0x8"

    foreign = String.replace(prefix, source, "Creature-other")
    other_target = String.replace(payload, "Player-76-0BE7FABE", "Player-test-b")

    periodic =
      payload
      |> String.replace("SPELL_DAMAGE", "SPELL_PERIODIC_DAMAGE")
      |> String.replace(",AOE\n", "\n")

    content =
      "9/6/2026 12:33:00.000-4  ENCOUNTER_START,3421,\"The Twin Fangs\",15,20\n" <>
        "9/6/2026 12:33:00.100-4  SPELL_CAST_SUCCESS,#{prefix}\n" <>
        "9/6/2026 12:33:01.500-4  SPELL_CAST_SUCCESS,#{prefix}\n" <>
        "9/6/2026 12:33:01.900-4  SPELL_CAST_SUCCESS,#{foreign}\n" <>
        "9/6/2026 12:33:02.000-4  #{payload}" <>
        "9/6/2026 12:33:02.001-4  #{other_target}" <>
        "9/6/2026 12:33:02.002-4  #{periodic}" <>
        "9/6/2026 12:33:02.050-4  SPELL_CAST_SUCCESS,#{prefix}\n" <>
        "9/6/2026 12:33:02.100-4  #{payload}"

    File.write!(path, content)

    assert {:ok, %{1_293_295 => obs}} =
             WeGoNext.Analysis.Tools.DiscoveryBronze.read(
               path,
               %{start_byte: 0, end_byte: byte_size(content)},
               [1_293_295]
             )

    assert obs.targets == [2]
    assert obs.matched_hits == 2
    assert obs.aoe == 3
    assert obs.unknown == 1
    assert obs.cast_sample.timestamp == "9/6/2026 12:33:01.500-4"
  end

  defp drain(args, session, page) do
    assert byte_size(Jason.encode!(page)) <= 8192

    if page.truncated do
      assert {:ok, next} = Discovery.run(Map.put(args, "cursor", page.next_cursor), session)
      {rows, evidence} = drain(args, session, next)
      {page.data ++ rows, page.evidence ++ evidence}
    else
      {page.data, page.evidence}
    end
  end

  defp pull(log, index, attrs \\ %{}) do
    start = DateTime.add(~U[2026-09-06 16:32:15.482000Z], index * 600, :second)

    Repo.insert!(%Encounter{
      combat_log_file_id: log.id,
      name: "The Twin Fangs",
      wow_encounter_id: "3421",
      start_byte: Map.get(attrs, :start_byte, index),
      start_time: Map.get(attrs, :start_time, start)
    })

    Repo.insert!(
      struct(
        DimEncounter,
        Map.merge(
          %{
            source_file_path: log.file_path,
            name: "The Twin Fangs",
            wow_encounter_id: "3421",
            start_byte: index,
            start_time: start,
            difficulty_id: 15
          },
          attrs
        )
      )
    )
  end

  defp hit(dim, spell, guid, amount, index) do
    Repo.insert!(%DamageTakenEvent{
      encounter_dim_id: dim.id,
      combat_log_event_index: index,
      event_type: "SPELL_DAMAGE",
      occurred_at_ms_into_fight: 1000 + index,
      timestamp: "9/6/2026 12:32:16.482-4",
      target_guid: guid,
      source_guid: "Creature-boss",
      spell_id: spell,
      spell_name: "Spell #{spell}",
      amount: amount
    })
  end
end
