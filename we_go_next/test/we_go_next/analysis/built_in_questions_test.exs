defmodule WeGoNext.Analysis.BuiltInQuestionsTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Analysis.{BuiltInQuestions, Playbooks, Registry}

  test "a mechanic scope never silently widens to a whole night or pull" do
    for scope <- [
          %{"log" => 1, "mechanic" => "Eternal Venom"},
          %{"log" => 1, "mechanic" => "Eternal Venom", "pull_ids" => [41]}
        ] do
      assert BuiltInQuestions.scope_kind(scope) == "mechanic"
      assert {:error, _} = BuiltInQuestions.prepare("first_deaths", scope)
    end
  end

  test "the first eight research questions have explicit scopes and executable bindings" do
    questions = BuiltInQuestions.all()

    assert Enum.map(questions, & &1.id) ==
             ~w(wipe_cause first_deaths avoidable_damage common_wipe_cause preventable_deaths low_performers padding costly_mechanic)

    books = Playbooks.load() |> Enum.map(& &1.id)

    for question <- questions do
      assert question.scopes != []
      assert Enum.all?(question.scopes, &(&1 in ~w(night encounter pull)))

      if BuiltInQuestions.deterministic?(question) do
        assert Registry.fetch(question.tool) != nil
        refute Map.has_key?(question, :playbook)
      else
        assert question.playbook in books
        assert Enum.all?(question.tools, &(Registry.fetch(&1) != nil))
      end
    end

    for id <- ~w(low_performers padding) do
      assert "damage_done" in BuiltInQuestions.fetch(id).tools
    end

    assert BuiltInQuestions.scope_kind(%{"log" => 1}) == "night"
    assert BuiltInQuestions.scope_kind(%{"log" => 1, "boss" => "Sszorak"}) == "encounter"

    assert BuiltInQuestions.scope_kind(%{"log" => 1, "boss" => "Sszorak", "pull_number" => 1}) ==
             "pull"
  end
end
