defmodule WeGoNext.Analysis.DiscoveryRealLogTest do
  @moduledoc "Optional full Sept 6 replay and five-second executor check; isolated test DB only."
  use WeGoNext.DataCase, async: false
  alias WeGoNext.{CombatLogFile, CombatLogParser, Repo}
  alias WeGoNext.Analysis.{Executor, Session}
  alias WeGoNext.Analysis.Tools.Discovery
  alias WeGoNext.Encounters.Encounter
  alias WeGoNext.Gold.DimEncounter
  alias WeGoNext.Silver.{DamageTakenEvent, PlayerInfo, Projector}

  @tag skip: is_nil(System.get_env("ANALYSIS_REAL_LOG"))
  @tag timeout: 180_000
  test "full Sept 6 discovery agrees with independent CSV counts within the executor budget" do
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    path = System.fetch_env!("ANALYSIS_REAL_LOG")
    user = Repo.insert!(%WeGoNext.Accounts.User{name: "discovery-full"})
    log = Repo.insert!(%CombatLogFile{user_id: user.id, file_path: path})
    session = Repo.insert!(%Session{combat_log_file_id: log.id, started_at: DateTime.utc_now()})
    {:ok, boundaries, _} = CombatLogParser.scan_boundaries(path, 0)
    pulls = Enum.filter(boundaries, &(&1.wow_encounter_id == "3421"))

    for pull <- pulls do
      [_, hour] = String.split(pull.start_timestamp, " ", parts: 2)

      {:ok, start, _} =
        DateTime.from_iso8601("2026-09-06T" <> String.replace_suffix(hour, "-4", "000-04:00"))

      attrs = %{
        name: pull.name,
        wow_encounter_id: "3421",
        start_byte: pull.start_byte,
        end_byte: pull.end_byte,
        start_time: start
      }

      Repo.insert!(struct(Encounter, Map.put(attrs, :combat_log_file_id, log.id)))

      dim =
        Repo.insert!(
          struct(DimEncounter, Map.merge(attrs, %{source_file_path: path, difficulty_id: 15}))
        )

      {:ok, events} =
        CombatLogParser.parse_events_filtered(
          path,
          pull.start_byte,
          pull.end_byte,
          pull.start_timestamp,
          %{
            spell_ids: [1_294_976, 1_290_480, 1_293_295],
            event_types: ["SPELL_DAMAGE", "SPELL_PERIODIC_DAMAGE", "RANGE_DAMAGE"]
          }
        )

      projection = Projector.project(dim.id, events)

      for {schema, key} <- [{DamageTakenEvent, :damage_taken_event}, {PlayerInfo, :player_info}] do
        Map.fetch!(projection, key)
        |> Enum.map(&Map.put(&1, :inserted_at, DateTime.utc_now()))
        |> Enum.chunk_every(1000)
        |> Enum.each(&Repo.insert_all(schema, &1))
      end
    end

    {us, result} = :timer.tc(fn -> Executor.run(Discovery, %{}, session) end)
    assert {:ok, first} = result
    rows = drain(session, first)
    assert length(pulls) == 8
    # Python csv over the original full log, amount column 31. Not NIF-derived.
    for {spell, hits, damage} <- [
          {1_294_976, 33_726, 1_744_791_708},
          {1_290_480, 58_511, 1_080_211_035},
          {1_293_295, 147, 37_082_626}
        ] do
      selected = Enum.filter(rows, &(&1.spell_id == spell))
      assert length(selected) == 8

      assert Enum.all?(
               selected,
               &(&1.hits == hits and &1.total_damage == damage and &1.players_hit == 23 and
                   &1.pull_count == 8)
             )
    end

    assert us < 5_000_000
    IO.puts("Full Sept 6 discovery: #{Float.round(us / 1000, 1)} ms, 8 pulls, 92384 player hits")
  end

  defp drain(session, page) do
    assert byte_size(Jason.encode!(page)) <= 8192

    if page.truncated do
      assert {:ok, next} = Executor.run(Discovery, %{"cursor" => page.next_cursor}, session)
      page.data ++ drain(session, next)
    else
      page.data
    end
  end
end
