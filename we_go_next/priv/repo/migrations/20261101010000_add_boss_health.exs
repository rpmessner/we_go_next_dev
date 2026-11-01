defmodule WeGoNext.Repo.Migrations.AddBossHealth do
  use Ecto.Migration

  def change do
    create table(:boss_health, prefix: "silver") do
      add :encounter_dim_id, references(:dim_encounter, prefix: "gold", on_delete: :delete_all), null: false
      add :unit_guid, :text, null: false
      add :unit_name, :text
      add :max_hp, :bigint, null: false
      add :last_hp, :bigint, null: false
      add :last_observed_ms, :bigint, null: false
      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create unique_index(:boss_health, [:encounter_dim_id, :unit_guid], prefix: "silver")
    create constraint(:boss_health, :boss_health_valid_hp, prefix: "silver", check: "max_hp > 0 AND last_hp >= 0 AND last_hp <= max_hp AND last_observed_ms >= 0")

    alter table(:dim_encounter, prefix: "gold") do
      add :silver_boss_health_derivation_version, :integer
    end
  end
end
