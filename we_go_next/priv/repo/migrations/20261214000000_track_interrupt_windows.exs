defmodule WeGoNext.Repo.Migrations.TrackInterruptWindows do
  use Ecto.Migration

  def change do
    alter table(:interrupt_opportunity, prefix: "silver") do
      add(:cast_started_ms, :integer)
    end

    alter table(:dim_encounter, prefix: "gold") do
      add(:silver_interrupt_derivation_version, :integer)
    end
  end
end
