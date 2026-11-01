defmodule WeGoNext.Analysis.BuiltInQuestions do
  @moduledoc "The research's first eight questions, declared as Tool or Playbook bindings."
  alias WeGoNext.Analysis

  @all_scopes ~w(night encounter pull)
  @questions [
    %{
      id: "wipe_cause",
      title: "Why did this pull wipe?",
      scopes: ~w(pull),
      tool: "wipe_cause",
      note: "Earliest deciding deaths, not proof of the first mistake."
    },
    %{
      id: "first_deaths",
      title: "Who died first, to what, and was it avoidable?",
      scopes: @all_scopes,
      tool: "deaths",
      note: "Recorded deaths and survival evidence; unknown avoidability stays unknown."
    },
    %{
      id: "avoidable_damage",
      title: "Who took avoidable damage, from which spells, how often?",
      scopes: @all_scopes,
      tool: "failures",
      note: "Code-defined failure facts only. Empty facts do not prove a clean pull."
    },
    %{
      id: "common_wipe_cause",
      title: "What was the most common wipe cause on this boss tonight?",
      scopes: ~w(encounter),
      tool: "wipe_cause",
      note: "Deciding killing blows and recurrence across requested wipes."
    },
    %{
      id: "preventable_deaths",
      title: "Which deaths were preventable?",
      scopes: @all_scopes,
      playbook: "between-pulls",
      tools: ~w(deaths log_events),
      note: "Observed defensives and consumables, not assumed cooldown availability."
    },
    %{
      id: "low_performers",
      title: "Who are our low performers on this boss?",
      scopes: ~w(encounter pull),
      playbook: "between-pulls",
      tools: ~w(damage_done deaths failures),
      note:
        "Within-raid damage and priority targets, with death and role context. No population rankings."
    },
    %{
      id: "padding",
      title: "Who is padding: total versus boss and priority damage?",
      scopes: ~w(encounter pull),
      playbook: "between-pulls",
      tools: ~w(damage_done),
      note: "Uses authored priority targets. Other damage is not proof of padding."
    },
    %{
      id: "costly_mechanic",
      title: "Which mechanic is costing us the most?",
      scopes: @all_scopes,
      playbook: "between-pulls",
      tools: ~w(failures deaths damage_taken),
      note: "Separate observed impact from causal hypotheses."
    }
  ]

  def all, do: @questions
  def fetch(id), do: Enum.find(@questions, &(&1.id == id))
  def deterministic?(question), do: Map.has_key?(question, :tool)

  def scope_kind(%{"mechanic" => _}), do: "mechanic"
  def scope_kind(%{"pull_number" => _}), do: "pull"
  def scope_kind(%{"pull_ids" => [_ | _]}), do: "pull"
  def scope_kind(%{"boss" => _}), do: "encounter"
  def scope_kind(_), do: "night"

  def prepare(id, scope) do
    with %{} = question <- fetch(id),
         true <- scope_kind(scope) in question.scopes do
      prepare_question(question, scope)
    else
      nil ->
        {:error, "Unknown built-in question."}

      false ->
        {:error, scope_error(id, scope_kind(scope))}
    end
  end

  defp scope_error(_, "mechanic"),
    do:
      "This built-in needs a night, encounter or pull scope. Select that scope in the tree; mechanic filters are not silently dropped."

  defp scope_error(id, _),
    do:
      "Select #{if id == "wipe_cause", do: "a pull", else: "an encounter or pull"} in the tree for this question."

  defp prepare_question(%{tool: tool} = question, scope) do
    pulls = Analysis.ReadModel.pulls(%{combat_log_file_id: scope["log"]})

    ids =
      pulls
      |> Enum.filter(&in_scope?(&1, scope))
      |> Enum.map(& &1.pull_id)
      |> Enum.reject(&is_nil/1)

    if ids == [] do
      {:error, "No medallion pulls in this scope. Import or rebuild the log first."}
    else
      {:ok, question.title, [kind: :builtin, builtin_tool: {tool, %{"pulls" => ids}}]}
    end
  end

  defp prepare_question(question, _scope), do: {:ok, question.title, []}

  defp in_scope?(pull, %{"pull_ids" => ids}) when ids != [], do: pull.pull_id in ids

  defp in_scope?(pull, %{"boss" => boss, "pull_number" => number}),
    do: pull.boss == boss and pull.number == number

  defp in_scope?(pull, %{"boss" => boss}), do: pull.boss == boss
  defp in_scope?(_, _), do: true

  def answer(id, args) do
    case fetch(id) do
      %{tool: tool} -> Analysis.call_tool(tool, args)
      _ -> {:error, "Unknown deterministic built-in question"}
    end
  end
end
