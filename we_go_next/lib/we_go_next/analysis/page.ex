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

    [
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
  end

  def scope_key(question, scopes) do
    scope = question.scope

    match =
      Enum.find(scopes, fn entry ->
        entry.scope == scope or same_pull?(entry, scope)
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
