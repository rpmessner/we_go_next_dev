defmodule WeGoNext.Analysis.Tools.WipeCause do
  @moduledoc "Deterministic wipe attribution from stamped gold rows."
  @behaviour WeGoNext.Analysis.Tool
  import Ecto.Query
  alias WeGoNext.Analysis.{PullScope, Result}
  alias WeGoNext.Gold.{DimEncounter, FactWipeCause}
  alias WeGoNext.{Freshness, Repo}

  def name, do: "wipe_cause"

  def description do
    "Why did this pull wipe? First three player deaths strictly before end minus 30 seconds, " <>
      "excluding kills and resets under 10s. Reads gold, never a model. These are earliest survival " <>
      "losses, not proof of the first mistake or causation. Unknown avoidability stays null. " <>
      "Includes the most common deciding killing blow across ALL requested pulls (death count, " <>
      "not pull count; ties by spell id); null when no blow kills at least twice. Missing/stale gold or silver must be rebuilt/reimported. " <>
      "recurring_across_wipes groups by encounter_id and encounter_name, with blows on at least two distinct current wipes of that boss (not only deciding deaths). " <>
      "Follow next_cursor with identical arguments."
  end

  def input_schema, do: PullScope.schema("pulls")

  def run(args, session) do
    with {:ok, pulls} <- PullScope.fetch(args["pulls"], session) do
      ids = Enum.map(pulls, & &1.pull_id)
      dimensions = Repo.all(from(e in DimEncounter, where: e.id in ^ids)) |> Map.new(&{&1.id, &1})
      facts = FactWipeCause.rows(ids)
      grouped = Enum.group_by(facts, & &1.encounter_dim_id)
      common = most_common(facts)
      recurring = recurring_for_pulls(dimensions)

      rows =
        Enum.flat_map(pulls, fn pull ->
          dimension = Map.fetch!(dimensions, pull.pull_id)
          status = status(dimension)
          deaths = Map.get(grouped, pull.pull_id, [])
          data = if deaths == [], do: [%{pull_id: pull.pull_id, status: status}], else: deaths

          Enum.map(data, fn row ->
            ms = row[:died_at_ms_into_fight]

            {Map.merge(row, %{pull_id: pull.pull_id, status: status}),
             PullScope.evidence(pull, "gold.fact_wipe_cause", ms)}
          end)
        end)

      Result.page(rows, args, {name(), session.id}, fn page ->
        %{
          deciding_deaths: page,
          most_common_deciding_killing_blow: common,
          recurring_across_wipes: recurring,
          model_calls: 0,
          model_cost_usd: 0
        }
      end)
    end
  end

  def most_common(rows) do
    rows
    |> Enum.reject(&is_nil(&1.killing_blow_spell_id))
    |> Enum.group_by(& &1.killing_blow_spell_id)
    |> Enum.sort_by(fn {spell, deaths} -> {-length(deaths), spell} end)
    |> case do
      [] ->
        nil

      [{_spell, [_single]} | _] ->
        nil

      [{spell, deaths} | _] ->
        %{spell_id: spell, count: length(deaths), spell_name: hd(deaths).killing_blow_spell_name}
    end
  end

  defp recurring_for_pulls(dimensions) do
    ids =
      for {id, dim} <- dimensions,
          status(dim) == "current" and Freshness.current?(dim, :failures),
          do: id

    WeGoNext.Silver.Death
    |> where([d], d.encounter_dim_id in ^ids)
    |> Repo.all()
    |> recurring_for_encounters(dimensions)
  end

  @doc "Recurring killing blows grouped by boss encounter, not the whole night."
  def recurring_for_encounters(deaths, dimensions) do
    deaths
    |> Enum.group_by(fn death -> dimensions[death.encounter_dim_id].wow_encounter_id end)
    |> Enum.flat_map(fn {id, deaths} ->
      case recurring_deaths(deaths) do
        [] ->
          []

        blows ->
          [
            %{
              encounter_id: id,
              encounter_name: dimensions[hd(deaths).encounter_dim_id].name,
              blows: blows
            }
          ]
      end
    end)
    |> Enum.sort_by(&{&1.encounter_name, &1.encounter_id})
  end

  @doc "All player killing blows recurring on distinct current wipes, not only deciding deaths."
  def recurring_deaths(deaths) do
    deaths
    |> Enum.map(fn death ->
      %{
        encounter_dim_id: death.encounter_dim_id,
        killing_blow_spell_id: death.killing_blow_spell_id,
        killing_blow_spell_name:
          (WeGoNext.KillingBlow.select(death.damage_recap, death.target_guid) || %{})[
            "spell_name"
          ]
      }
    end)
    |> recurring_across_wipes()
  end

  @doc "Repeated blows across distinct wipes, never two deaths on one pull."
  def recurring_across_wipes(rows) do
    rows
    |> Enum.reject(&is_nil(&1.killing_blow_spell_id))
    |> Enum.group_by(& &1.killing_blow_spell_id)
    |> Enum.map(fn {spell, deaths} ->
      %{
        spell_id: spell,
        spell_name: hd(deaths).killing_blow_spell_name,
        pulls: deaths |> Enum.map(& &1.encounter_dim_id) |> Enum.uniq() |> length()
      }
    end)
    |> Enum.filter(&(&1.pulls >= 2))
    |> Enum.sort_by(&{-&1.pulls, &1.spell_id})
  end

  defp status(e) do
    freshness = Freshness.classify(e)

    cond do
      freshness.silver_deaths != :current ->
        "stale_silver_deaths"

      freshness.wipe_cause != :current or freshness.failures == :partial ->
        "missing_or_stale_gold"

      e.success == true ->
        "kill"

      is_integer(e.fight_time_ms) and e.fight_time_ms < 10_000 ->
        "reset"

      true ->
        "current"
    end
  end
end
