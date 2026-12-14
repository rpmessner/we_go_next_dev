defmodule WeGoNext.Analysis.Tools.Discovery do
  @moduledoc "Read-only, session-scoped discovery evidence; never authors mechanic intent."
  @behaviour WeGoNext.Analysis.Tool
  import Ecto.Query
  alias WeGoNext.Analysis.{PullScope, ReadModel, Result, Tool}
  alias WeGoNext.Analysis.Tools.DiscoveryBronze
  alias WeGoNext.Gold.DimEncounter
  alias WeGoNext.Repo

  def name, do: "discovery"

  def description do
    "Rank uncatalogued player-damage spells by total damage descending (ties: spell id). Optional pulls are gold ids in this session log; omit for the whole session log, or filter night (YYYY-MM-DD UTC). Active gold catalog mechanics are excluded per pull, including linked cone impact/debuff spells, boss/difficulty and validity windows. Each candidate/pull row repeats scope-wide totals and rank; evidence gives that pull's damage, players and first/last hit times. ST/AOE shares use all observed bronze hits as denominator, with unknown suffixes explicit. Cast sparsity matches same-source/same-spell SPELL_CAST_SUCCESS in the preceding 1000ms only when unique; periodic hits stay unmatched. Missing bronze is explicit, never zero coverage. Observations are NOT avoidability, raid-wide intent or blame. Follow next_cursor with identical filters; pagination includes every candidate/pull citation."
  end

  def input_schema do
    Tool.schema(%{
      "pulls" => PullScope.schema("pulls")["properties"]["pulls"],
      "night" => %{"type" => "string", "format" => "date"}
    })
  end

  def run(args, session) do
    with {:ok, selected} <- scope(args["pulls"], session) do
      pulls = Enum.filter(selected, &matches_night?(&1, args["night"]))
      ids = Enum.map(pulls, & &1.pull_id)
      rows = candidates(ids)
      dims = Repo.all(from(d in DimEncounter, where: d.id in ^ids)) |> Map.new(&{&1.id, &1})
      path = WeGoNext.Bronze.LogPath.path_or_nil(ReadModel.log(session))
      ranked = rank(rows)

      Result.page_with(ranked, args, {name(), session.id}, &prepare(&1, pulls, dims, path))
    end
  end

  defp prepare(remaining, pulls, dims, path) do
    # Enrich a bounded batch after applying the cursor. Batch spells share
    # one bronze pass per pull, rather than rescanning for every candidate.
    remaining
    |> Stream.chunk_every(16)
    |> Stream.flat_map(&prepare_batch(&1, pulls, dims, path))
  end

  defp prepare_batch(batch, pulls, dims, path) do
    pulls_by_id = Map.new(pulls, &{&1.pull_id, &1})
    candidates = Enum.uniq_by(batch, &elem(&1, 0))
    hits = Enum.flat_map(candidates, &elem(&1, 1))
    bronze = bronze(hits, dims, path)

    summaries =
      Map.new(candidates, fn {spell, hits, rank, _} ->
        {spell, summary(spell, hits, rank, length(pulls), bronze)}
      end)

    Enum.map(batch, fn {spell, _, _, hit} ->
      {Map.put(summaries[spell], :pull_id, hit.pull_id),
       evidence(hit, pulls_by_id[hit.pull_id], bronze[hit.pull_id])}
    end)
  end

  defp scope(nil, session),
    do: {:ok, session |> ReadModel.pulls() |> Enum.reject(&is_nil(&1.pull_id))}

  defp scope(ids, session), do: PullScope.fetch(ids, session)

  defp matches_night?(_, nil), do: true

  defp matches_night?(pull, night),
    do:
      not is_nil(pull.start_time) and Date.to_iso8601(DateTime.to_date(pull.start_time)) == night

  defp candidates(ids) do
    # Match the existing RuleSelector's difficulty inheritance. Global criteria
    # are intentionally independent of boss difficulty, as in fact rebuilds.
    sql = """
    WITH covered AS (
      SELECT e.id AS pull_id, c.spell_id, c.threshold
      FROM gold.dim_encounter e JOIN gold.dim_mechanic_criterion c ON c.active
      AND (c.valid_from IS NULL OR e.start_time >= c.valid_from)
      AND (c.valid_until IS NULL OR e.start_time < c.valid_until)
      AND (c.boss_encounter_id IS NULL OR (c.boss_encounter_id = e.wow_encounter_id
        AND (c.difficulty_id IS NULL OR c.difficulty_id = ANY(CASE
          WHEN e.difficulty_id = 14 THEN ARRAY[14]
          WHEN e.difficulty_id = 15 THEN ARRAY[14,15]
          ELSE ARRAY[14,15,16] END))))
      WHERE e.id = ANY($1)
    ), damage AS MATERIALIZED (
      SELECT d.encounter_dim_id, d.spell_id, min(d.spell_name) AS spell_name,
        sum(d.amount)::bigint AS damage, count(*) AS hits,
        array_agg(DISTINCT d.target_guid) AS players,
        min(d.occurred_at_ms_into_fight) AS first_hit,
        max(d.occurred_at_ms_into_fight) AS last_hit,
        count(DISTINCT d.target_guid) AS player_count
      FROM silver.damage_taken_event d
      WHERE d.encounter_dim_id = ANY($1) AND d.spell_id > 0
        AND d.target_guid LIKE 'Player-%'
      GROUP BY d.encounter_dim_id, d.spell_id
    )
    SELECT d.encounter_dim_id, d.spell_id, d.spell_name, d.damage,
      d.hits, d.players, d.first_hit, d.last_hit, d.player_count,
      (SELECT count(*) FROM silver.death x WHERE x.encounter_dim_id = d.encounter_dim_id
        AND x.killing_blow_spell_id = d.spell_id),
      (SELECT count(*) FROM silver.player_info p WHERE p.encounter_dim_id = d.encounter_dim_id)
    FROM damage d
    WHERE NOT EXISTS (SELECT 1 FROM covered c WHERE c.pull_id = d.encounter_dim_id
        AND (c.spell_id = d.spell_id
          OR c.threshold->'impact_spell_ids' @> to_jsonb(d.spell_id)
          OR c.threshold->'hit_debuff_spell_ids' @> to_jsonb(d.spell_id)))
    """

    Repo.query!(sql, [ids]).rows
    |> Enum.map(fn [pull, spell, name, damage, hits, players, first, last, count, deaths, roster] ->
      %{
        pull_id: pull,
        spell_id: spell,
        spell_name: name,
        damage: damage,
        hits: hits,
        players: players,
        first_hit_ms: first,
        last_hit_ms: last,
        players_hit: count,
        killing_blows: deaths,
        roster_players: roster
      }
    end)
  end

  defp bronze(rows, _dims, nil), do: Map.new(rows, &{&1.pull_id, {:error, :unresolved}})

  defp bronze(rows, dims, path) do
    rows
    |> Enum.group_by(& &1.pull_id)
    |> Task.async_stream(
      fn {id, hits} ->
        {id, DiscoveryBronze.read(path, dims[id], Enum.map(hits, & &1.spell_id))}
      end,
      max_concurrency: 4,
      timeout: :infinity
    )
    |> Map.new(fn {:ok, result} -> result end)
  end

  defp rank(rows) do
    rows
    |> Enum.group_by(& &1.spell_id)
    |> Enum.sort_by(fn {spell, hits} -> {-Enum.sum_by(hits, & &1.damage), spell} end)
    |> Enum.with_index(1)
    |> Enum.flat_map(fn {{spell, hits}, rank} ->
      hits
      |> Enum.sort_by(& &1.pull_id)
      |> Enum.map(&{spell, hits, rank, &1})
    end)
  end

  defp summary(spell, hits, rank, scope_count, bronze) do
    observations = Enum.map(hits, &observation(bronze[&1.pull_id], &1))
    complete = Enum.all?(observations, &(&1.status == "available"))
    st = Enum.sum_by(observations, & &1.st)
    aoe = Enum.sum_by(observations, & &1.aoe)
    unknown = Enum.sum_by(observations, & &1.unknown)
    count = st + aoe + unknown
    targets = Enum.flat_map(observations, & &1.targets)

    %{
      rank: rank,
      spell_id: spell,
      spell_name: hd(hits).spell_name,
      total_damage: Enum.sum_by(hits, & &1.damage),
      hits: Enum.sum_by(hits, & &1.hits),
      players_hit: hits |> Enum.flat_map(& &1.players) |> Enum.uniq() |> length(),
      pull_count: length(hits),
      scope_pull_count: scope_count,
      killing_blows: Enum.sum_by(hits, & &1.killing_blows),
      st_share: share(st, count, complete),
      aoe_share: share(aoe, count, complete),
      unknown_suffix_share: share(unknown, count, complete),
      bronze_hits: count,
      bronze_complete: complete,
      matched_casts: length(targets),
      targets_per_cast: sparsity(targets),
      matched_hits: Enum.sum_by(observations, & &1.matched_hits)
    }
  end

  defp evidence(hit, pull, bronze) do
    obs = observation(bronze, hit)

    PullScope.evidence(
      pull,
      "silver.damage_taken_event + silver.death + gold.dim_mechanic_criterion"
    )
    |> Map.merge(
      Map.take(hit, [
        :spell_id,
        :damage,
        :hits,
        :players_hit,
        :first_hit_ms,
        :last_hit_ms,
        :killing_blows,
        :roster_players
      ])
    )
    |> Map.merge(%{
      bronze_status: obs.status,
      bronze_source: "bronze.combat_log",
      st_hits: obs.st,
      aoe_hits: obs.aoe,
      unknown_suffix_hits: obs.unknown,
      matched_casts: length(obs.targets),
      targets_per_cast: sparsity(obs.targets),
      matched_hits: obs.matched_hits,
      cast_sample: obs.cast_sample,
      hit_cluster_targets: sparsity(obs.clusters)
    })
  end

  defp observation({:ok, by_spell}, hit) do
    obs = Map.get(by_spell, hit.spell_id, DiscoveryBronze.empty("available"))

    if obs.st + obs.aoe + obs.unknown == hit.hits,
      do: obs,
      else: %{obs | status: "silver_bronze_mismatch"}
  end

  defp observation({:error, _}, _), do: DiscoveryBronze.empty("unavailable")
  defp share(_, _, false), do: nil
  defp share(_, 0, _), do: nil
  defp share(value, total, _), do: value / total
  defp sparsity([]), do: nil

  defp sparsity(targets),
    do: %{
      min: Enum.min(targets),
      max: Enum.max(targets),
      mean: Enum.sum(targets) / length(targets)
    }
end
