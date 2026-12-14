defmodule WeGoNext.Gold.InterruptOutcomes do
  @moduledoc """
  Classifies silver windows against the same effective criterion as fact rebuilds.
  A catalog hint can retain a completion for context, but cannot make it a miss.
  """
  import Ecto.Query
  alias WeGoNext.Gold.FactFailure.RuleSelector
  alias WeGoNext.Silver.InterruptOpportunity
  alias WeGoNext.Repo

  # Rank separately per pull, including when the Tool requests several at once.
  def rules(ids) do
    sql = """
    SELECT d.id, rule.spell_id, rule.required, rule.spell_name, rule.id
    FROM gold.dim_encounter d
    CROSS JOIN LATERAL (
      WITH encounter_scope AS (
        SELECT d.wow_encounter_id, d.difficulty_id, d.start_time
      ), #{RuleSelector.selected_criteria_cte()}
      SELECT id, spell_id, spell_name, COALESCE(threshold->>'must_interrupt', 'true') = 'true' AS required
      FROM selected_criteria WHERE mechanic_type = 'interrupt'
    ) rule
    WHERE d.id = ANY($1)
    """

    Repo.query!(sql, [ids]).rows
    |> Enum.group_by(&hd/1)
    |> Map.new(fn {id, rows} ->
      {id,
       Map.new(rows, fn [_, spell, required, name, criterion] ->
         {spell, %{required: required, spell_name: name, id: criterion}}
       end)}
    end)
  end

  def for_pull(id) do
    Map.get(rules([id]), id, %{})
  end

  def observations(id, rules) do
    InterruptOpportunity
    |> where([row], row.encounter_dim_id == ^id)
    |> select(
      [row],
      map(row, [
        :interrupted_spell_id,
        :success,
        :cast_started_ms,
        :target_npc_guid,
        :opportunity_ms_into_fight
      ])
    )
    |> Repo.all()
    |> Enum.map(&Map.put(&1, :outcome, classify(&1, rules)))
  end

  def classify(%{success: true}, _rules), do: :kick
  def classify(%{cast_started_ms: nil}, _rules), do: :non_actionable

  def classify(row, rules) do
    if match?(%{required: true}, rules[row.interrupted_spell_id]),
      do: :miss,
      else: :non_actionable
  end

  def counts(rows) do
    Map.merge(%{kick: 0, miss: 0, non_actionable: 0}, Enum.frequencies_by(rows, & &1.outcome))
  end

  def explanation do
    "Only a completed cast with a matching start and a required interrupt rule counts as a miss. Other completions are non-actionable. No assignment or kick availability is inferred."
  end
end
