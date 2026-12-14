defmodule WeGoNext.Silver do
  @moduledoc """
  Public API for projecting and persisting silver medallion rows.
  """

  import Ecto.Query

  alias WeGoNext.Gold.DimEncounter
  alias WeGoNext.Repo

  alias WeGoNext.Silver.{
    BossHealth,
    DamageDone,
    DamageTaken,
    DamageTakenEvent,
    Death,
    DeathDerivation,
    DebuffApplication,
    DefensiveBuffWindow,
    InterruptOpportunity,
    PlayerInfo,
    Projection,
    Projector,
    SurvivalAction
  }

  @insert_all_parameter_limit 60_000

  @type persist_result :: %{
          projection: Projection.t(),
          counts: %{atom() => non_neg_integer()}
        }

  @doc """
  Projects and persists silver rows for a gold encounter dimension.

  This API intentionally accepts normalized events directly. Log scanning and
  source file concerns belong in the bronze/log ingestion layer.
  """
  @spec project_and_persist(DimEncounter.t(), keyword()) ::
          {:ok, persist_result()} | {:error, term()}
  def project_and_persist(%DimEncounter{} = dim_encounter, opts) do
    with {:ok, events} <- Keyword.fetch(opts, :events),
         true <- is_list(events),
         spells = Map.keys(WeGoNext.Gold.InterruptOutcomes.for_pull(dim_encounter.id)),
         projection_opts =
           Keyword.put(Keyword.take(opts, [:death_window_ms]), :interrupt_spells, spells),
         projection = Projector.project(dim_encounter.id, events, projection_opts) do
      persist_projection(dim_encounter.id, projection)
    else
      :error -> {:error, :events_required}
      false -> {:error, :invalid_events}
    end
  end

  defp persist_projection(encounter_dim_id, %Projection{} = projection) do
    now = DateTime.utc_now()

    Repo.transaction(fn ->
      # Upserts alone retain now-excluded feigns. Prune absent natural keys,
      # preserving ids of real deaths across repeated projections.
      retained_deaths =
        Enum.reduce(projection.death, dynamic(false), fn row, retained ->
          dynamic(
            [d],
            ^retained or
              (d.target_guid == ^row.target_guid and
                 d.died_at_ms_into_fight == ^row.died_at_ms_into_fight)
          )
        end)

      removed_deaths = dynamic(not (^retained_deaths))

      Repo.delete_all(
        from(d in Death,
          where: d.encounter_dim_id == ^encounter_dim_id,
          where: ^removed_deaths
        )
      )

      Repo.delete_all(
        from(i in InterruptOpportunity, where: i.encounter_dim_id == ^encounter_dim_id)
      )

      Repo.delete_all(from(b in BossHealth, where: b.encounter_dim_id == ^encounter_dim_id))

      Repo.update_all(from(d in DimEncounter, where: d.id == ^encounter_dim_id),
        set: [
          silver_interrupt_derivation_version: InterruptOpportunity.current_version(),
          silver_death_derivation_version: DeathDerivation.current_version(),
          silver_boss_health_derivation_version: BossHealth.current_version()
        ]
      )

      %{
        boss_health:
          insert_rows(BossHealth, projection.boss_health, now, [:encounter_dim_id, :unit_guid], [
            :unit_name,
            :max_hp,
            :last_hp,
            :last_observed_ms
          ]),
        damage_taken:
          insert_rows(
            DamageTaken,
            projection.damage_taken,
            now,
            [:encounter_dim_id, :target_guid, :source_guid, :spell_id],
            [:total_amount, :hit_count, :max_hit, :overkill_total, :source_is_npc]
          ),
        damage_taken_event:
          insert_rows(
            DamageTakenEvent,
            projection.damage_taken_event,
            now,
            [:encounter_dim_id, :combat_log_event_index],
            [
              :event_type,
              :occurred_at_ms_into_fight,
              :timestamp,
              :target_guid,
              :target_name,
              :source_guid,
              :source_name,
              :source_is_npc,
              :spell_id,
              :spell_name,
              :spell_school,
              :amount,
              :overkill
            ]
          ),
        damage_done:
          insert_rows(
            DamageDone,
            projection.damage_done,
            now,
            [:encounter_dim_id, :source_guid, :target_guid, :spell_id],
            [:total_amount, :hit_count, :max_hit]
          ),
        death:
          insert_rows(
            Death,
            projection.death,
            now,
            [:encounter_dim_id, :target_guid, :died_at_ms_into_fight],
            [
              :killing_blow_spell_id,
              :killing_blow_source_guid,
              :damage_recap,
              :window_ms,
              :window_truncated,
              :window_events
            ]
          ),
        interrupt_opportunity:
          insert_rows(
            InterruptOpportunity,
            projection.interrupt_opportunity,
            now,
            [
              :encounter_dim_id,
              :target_npc_guid,
              :interrupted_spell_id,
              :opportunity_ms_into_fight
            ],
            [:success, :cast_started_ms, :interrupter_guid, :interrupting_spell_id]
          ),
        debuff_application:
          insert_rows(
            DebuffApplication,
            projection.debuff_application,
            now,
            [:encounter_dim_id, :target_guid, :source_guid, :spell_id, :applied_at_ms_into_fight],
            [:duration_ms, :stack_count]
          ),
        defensive_buff_window:
          insert_rows(
            DefensiveBuffWindow,
            projection.defensive_buff_window,
            now,
            [
              :encounter_dim_id,
              :target_guid,
              :source_guid,
              :spell_id,
              :started_at_ms_into_fight
            ],
            [:spell_name, :category, :ended_at_ms_into_fight, :duration_ms]
          ),
        survival_action:
          insert_rows(
            SurvivalAction,
            projection.survival_action,
            now,
            [
              :encounter_dim_id,
              :caster_guid,
              :target_guid,
              :spell_id,
              :used_at_ms_into_fight
            ],
            [:spell_name, :kind, :category, :heal_amount, :overheal_amount]
          ),
        player_info:
          insert_rows(
            PlayerInfo,
            projection.player_info,
            now,
            [:encounter_dim_id, :player_guid],
            [:player_name, :class_id, :spec_id, :item_level, :detected_role, :talents]
          )
      }
    end)
    |> case do
      {:ok, counts} -> {:ok, %{projection: projection, counts: counts}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp insert_rows(_schema, [], _now, _conflict_target, _replace_fields), do: 0

  defp insert_rows(schema, rows, now, conflict_target, replace_fields) do
    rows =
      Enum.map(rows, fn row ->
        Map.put(row, :inserted_at, now)
      end)
      |> dedupe_rows(conflict_target)

    rows
    |> Enum.chunk_every(insert_all_chunk_size(rows))
    |> Enum.reduce(0, fn chunk, total ->
      {count, _result} =
        Repo.insert_all(
          schema,
          chunk,
          on_conflict: {:replace, replace_fields},
          conflict_target: conflict_target
        )

      total + count
    end)
  end

  defp dedupe_rows(rows, conflict_target) do
    rows
    |> Map.new(fn row ->
      key = Enum.map(conflict_target, &Map.fetch!(row, &1))

      {key, row}
    end)
    |> Map.values()
  end

  defp insert_all_chunk_size(rows) do
    column_count =
      rows
      |> Enum.map(&map_size/1)
      |> Enum.max()

    max(1, div(@insert_all_parameter_limit, column_count))
  end
end
