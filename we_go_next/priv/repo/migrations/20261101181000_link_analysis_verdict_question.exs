defmodule WeGoNext.Repo.Migrations.LinkAnalysisVerdictQuestion do
  use Ecto.Migration

  def change do
    alter table(:verdicts, prefix: "analysis") do
      add(
        :question_id,
        references(:questions, type: :uuid, prefix: "analysis", on_delete: :restrict)
      )
    end

    create(index(:verdicts, [:question_id], prefix: "analysis"))
  end
end
