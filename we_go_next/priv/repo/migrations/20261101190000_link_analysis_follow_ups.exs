defmodule WeGoNext.Repo.Migrations.LinkAnalysisFollowUps do
  use Ecto.Migration

  def change do
    alter table(:questions, prefix: "analysis") do
      add(:parent_question_id, references(:questions, type: :uuid, prefix: "analysis", on_delete: :restrict))
    end
    create(index(:questions, [:parent_question_id], prefix: "analysis"))
  end
end
