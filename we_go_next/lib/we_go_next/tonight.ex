defmodule WeGoNext.Tonight do
  @moduledoc "Log-scoped break-page reads. No model calls or writes; unknown catalog intent stays unknown."
  import Ecto.Query
  alias WeGoNext.{Freshness, Importer, Repo}
  alias WeGoNext.Analysis.Tools.WipeCause
  alias WeGoNext.Gold.{DimEncounter, EncounterIdentity, FactWipeCause}
  alias WeGoNext.Silver.{BossHealth, Death}
  alias WeGoNext.Tonight.PullPipeline, as: M

  def load(nil), do: %{cards: [], repeating: []}

  def load(file) do
    pulls = file |> Importer.list_encounters() |> EncounterIdentity.attach_dim_encounter_ids(file)
    ids = Enum.map(pulls, & &1.dim_encounter_id) |> Enum.reject(&is_nil/1)
    dimensions = Repo.all(from(d in DimEncounter, where: d.id in ^ids)) |> Map.new(&{&1.id, &1})
    facts = FactWipeCause.rows(ids)
    grouped = Enum.group_by(facts, & &1.encounter_dim_id)
    deaths = Repo.all(from(d in Death, where: d.encounter_dim_id in ^ids))
    blows = Enum.group_by(deaths, & &1.encounter_dim_id)

    health =
      Repo.all(from(b in BossHealth, where: b.encounter_dim_id in ^ids))
      |> Enum.group_by(& &1.encounter_dim_id)

    cards =
      pulls
      |> Enum.reject(
        &(&1.success == false and is_integer(&1.fight_time_ms) and &1.fight_time_ms < 10_000)
      )
      |> Enum.with_index(1)
      |> Enum.map(fn {pull, number} ->
        dim = dimensions[pull.dim_encounter_id]
        rows = Map.get(grouped, pull.dim_encounter_id, [])
        {phase, ctx} = restore(pull, dim)

        %{
          key: pull.start_byte,
          public_id: pull.id,
          number: number,
          name: pull.name,
          phase: phase,
          ctx: ctx,
          outcome: if(pull.success, do: "Kill", else: "Wipe"),
          duration_ms: pull.fight_time_ms,
          source_key: dim && dim.source_encounter_key,
          error: pull.medallion_error,
          first_death: List.first(rows),
          top_blow: top_blow(Map.get(blows, pull.dim_encounter_id, [])),
          dim_id: pull.dim_encounter_id,
          boss_group: dim && {dim.wow_encounter_id, dim.difficulty_id},
          boss_remaining:
            if(phase == :ready,
              do: BossHealth.remaining(Map.get(health, pull.dim_encounter_id, []), pull.success)
            ),
          night_best: nil,
          best_pull: false
        }
      end)

    cards = with_night_best(cards)
    current_ids = for c <- cards, c.phase == :ready and c.outcome == "Wipe", do: c.dim_id

    repeating =
      WipeCause.recurring_for_encounters(
        Enum.filter(deaths, &(&1.encounter_dim_id in current_ids)),
        dimensions
      )

    %{cards: cards, repeating: repeating}
  end

  def progress_card(meta) do
    {phase, ctx} = advance({:waiting, M.initial()}, :encounter_start)

    %{
      key: meta.start_byte,
      public_id: nil,
      number: nil,
      name: meta.name,
      phase: phase,
      ctx: ctx,
      outcome: nil,
      duration_ms: nil,
      source_key: nil,
      error: nil,
      first_death: nil,
      top_blow: nil,
      dim_id: nil,
      boss_group: nil,
      boss_remaining: nil,
      night_best: nil,
      best_pull: false
    }
  end

  def apply_event(card, event) do
    {phase, ctx} = advance({card.phase, card.ctx}, event)
    %{card | phase: phase, ctx: ctx}
  end

  defp with_night_best(cards) do
    best =
      cards
      |> Enum.filter(
        &(&1.phase == :ready and &1.outcome == "Wipe" and is_number(&1.boss_remaining))
      )
      |> Enum.group_by(& &1.boss_group)
      |> Map.new(fn {group, wipes} ->
        {group, Enum.min_by(wipes, &{&1.boss_remaining, &1.number})}
      end)

    Enum.map(cards, fn card ->
      case best[card.boss_group] do
        nil ->
          card

        pull ->
          %{
            card
            | night_best: pull.boss_remaining,
              best_pull: card.outcome == "Wipe" and card.boss_remaining == pull.boss_remaining
          }
      end
    end)
  end

  defp restore(pull, dim) do
    started =
      Enum.reduce([:encounter_start, :encounter_end], {:waiting, M.initial()}, &advance(&2, &1))

    cond do
      pull.medallion_state == "failed" -> advance(started, :step_failed)
      pull.medallion_state != "complete" -> started
      is_nil(dim) -> advance(started, :step_failed)
      true -> restore_checks(started, dim)
    end
  end

  defp restore_checks(started, dim) do
    checking = Enum.reduce([:imported, :projected, :built], started, &advance(&2, &1))

    checking =
      if Freshness.current?(dim, [:silver_deaths, :boss_health, :wipe_cause, :failures]),
        do: checking,
        else: advance(checking, :rules_changed)

    advance(checking, :checks_done)
  end

  defp advance({state, ctx}, event) do
    {:ok, next, ctx, _} = M.step(state, event, ctx)
    {next, ctx}
  end

  defp top_blow(deaths) do
    deaths
    |> Enum.reject(&is_nil(&1.killing_blow_spell_id))
    |> Enum.group_by(& &1.killing_blow_spell_id)
    |> Enum.sort_by(fn {id, hits} -> {-length(hits), id} end)
    |> case do
      [] ->
        nil

      [{id, hits} | _] ->
        death = hd(hits)
        recap = WeGoNext.KillingBlow.select(death.damage_recap, death.target_guid) || %{}
        %{spell_id: id, spell_name: recap["spell_name"], count: length(hits)}
    end
  end
end
