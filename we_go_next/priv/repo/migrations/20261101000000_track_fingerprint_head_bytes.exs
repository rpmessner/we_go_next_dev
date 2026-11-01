defmodule WeGoNext.Repo.Migrations.TrackFingerprintHeadBytes do
  use Ecto.Migration

  def change do
    alter table(:combat_log_files) do
      # NULL means legacy/unknown: file_size is not the historical sample size.
      add(:head_bytes, :integer)
    end

    create(
      constraint(:combat_log_files, :combat_log_files_head_bytes_check,
        check: "head_bytes IS NULL OR head_bytes BETWEEN 0 AND 4096"
      )
    )
  end
end
