defmodule WeGoNext.Analysis.Page do
  @moduledoc "Database reads for the log-scoped Analysis tree; selection never starts a question."
  import Ecto.Query
  alias WeGoNext.{Analysis, CombatLogFile, Repo}
  alias WeGoNext.Analysis.{Question, Session}

  def logs(user_id) do
    Repo.all(
      from(l in CombatLogFile, where: l.user_id == ^user_id and not is_nil(l.last_parsed_at))
    )
    |> Enum.sort_by(&log_order/1, :desc)
  end

  defp log_order(log) do
    datetime = CombatLogFile.filename_datetime(log.file_path)
    {if(datetime, do: NaiveDateTime.to_erl(datetime), else: {{0, 1, 1}, {0, 0, 0}}), log.id}
  end

  def questions(nil), do: []

  def questions(log) do
    Repo.all(
      from(q in Question,
        join: s in Session,
        on: s.id == q.session_id,
        where: s.combat_log_file_id == ^log.id,
        order_by: [asc: q.inserted_at, asc: q.id]
      )
    )
  end

  def scopes(nil, _questions), do: []

  def scopes(log, questions) do
    pulls = Analysis.ReadModel.pulls(%{combat_log_file_id: log.id})
    night = %{key: "night", label: "Whole night", depth: 0, scope: %{"log" => log.id}}

    bosses = Enum.map(pulls, & &1.boss) ++ Enum.map(questions, & &1.scope["boss"])
    groups = bosses |> Enum.reject(&is_nil/1) |> Enum.uniq()

    scopes = [
      night
      | Enum.flat_map(groups, fn boss ->
          pulls = Enum.filter(pulls, &(&1.boss == boss))
          boss_scope = %{"log" => log.id, "boss" => boss}
          encounter = %{key: "boss:#{boss}", label: boss, depth: 1, scope: boss_scope}

          [
            encounter
            | Enum.map(pulls, fn pull ->
                %{
                  key: "pull:#{pull.public_encounter_id}",
                  label: "Pull #{pull.number} · #{pull.outcome}",
                  depth: 2,
                  scope:
                    Map.merge(boss_scope, %{
                      "pull_number" => pull.number,
                      "pull_ids" => List.wrap(pull.pull_id)
                    })
                }
              end)
          ]
        end)
    ]

    mechanics =
      questions |> Enum.map(& &1.scope) |> Enum.uniq() |> Enum.filter(&is_binary(&1["mechanic"]))

    scopes ++
      Enum.map(mechanics, fn scope ->
        %{
          key: "mechanic:#{Jason.encode!(scope)}",
          label: "Mechanic · #{scope["mechanic"]}",
          depth: if(scope["boss"], do: 2, else: 1),
          scope: scope
        }
      end)
  end

  def scope_path(scopes, key) do
    selected = Enum.find(scopes, &(&1.key == key))
    boss = selected && selected.scope["boss"]
    Enum.filter(scopes, &(&1.key == "night" or &1.key == "boss:#{boss}" or &1.key == key))
  end

  def tree(questions, scopes, key) do
    scoped = Enum.filter(questions, &(scope_key(&1, scopes) == key))
    ids = MapSet.new(scoped, & &1.id)
    roots = Enum.reject(scoped, &MapSet.member?(ids, &1.parent_question_id))
    Enum.flat_map(roots, &branch(&1, scoped, 0))
  end

  defp branch(question, questions, depth) do
    children = Enum.filter(questions, &(&1.parent_question_id == question.id))
    [{question, depth} | Enum.flat_map(children, &branch(&1, questions, depth + 1))]
  end

  def lineage(_questions, nil), do: []

  def lineage(questions, question),
    do: ancestors(Map.new(questions, &{&1.id, &1}), question, [], MapSet.new())

  defp ancestors(_by_id, nil, path, _seen), do: path

  defp ancestors(by_id, question, path, seen) do
    if MapSet.member?(seen, question.id) do
      path
    else
      ancestors(
        by_id,
        Map.get(by_id, question.parent_question_id),
        [question | path],
        MapSet.put(seen, question.id)
      )
    end
  end

  def scope_key(question, scopes) do
    scope = question.scope

    match =
      Enum.find(scopes, fn entry ->
        entry.scope == scope or (is_nil(scope["mechanic"]) and same_pull?(entry, scope))
      end)

    cond do
      match -> match.key
      scope["boss"] -> "boss:#{scope["boss"]}"
      true -> "night"
    end
  end

  defp same_pull?(%{depth: 2, scope: entry}, scope) do
    same_ids = scope["pull_ids"] not in [nil, []] and entry["pull_ids"] == scope["pull_ids"]
    entry["boss"] == scope["boss"] and (entry["pull_number"] == scope["pull_number"] or same_ids)
  end

  defp same_pull?(_, _), do: false
end
