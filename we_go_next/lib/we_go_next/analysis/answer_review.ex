defmodule WeGoNext.Analysis.AnswerReview do
  @moduledoc "Recorded answer evidence and coverage. Never re-executes a Tool to inspect a claim."
  import Ecto.Query
  alias WeGoNext.{Analysis, Repo}
  alias WeGoNext.Analysis.{Message, Question, ToolCall, Verdict}
  alias WeGoNext.Gold.DimEncounter

  def load(nil), do: %{calls: [], groups: [], evidence: [], verdicts: []}

  def load(question) do
    calls = calls(question)

    groups =
      calls
      |> Enum.group_by(&{&1.tool, Map.drop(&1.args, ["cursor", "session_id"])})
      |> Enum.sort_by(fn {{tool, args}, _} -> {tool, Jason.encode!(args)} end)
      |> Enum.map(fn {{tool, args}, pages} -> %{tool: tool, scope: args, pages: pages} end)

    evidence =
      for call <- calls,
          {row, index} <- Enum.with_index(result_rows(call.result["data"])),
          do: %{
            tool: call.tool,
            row: row,
            source: Enum.at(call.result["evidence"] || [], index),
            recap: recap(row)
          }

    verdicts =
      Repo.all(from(v in Verdict, where: v.question_id == ^question.id, order_by: [desc: v.id]))

    %{calls: calls, groups: groups, evidence: evidence, verdicts: verdicts}
  end

  defp result_rows(%{"deciding_deaths" => rows}), do: rows
  defp result_rows(data), do: List.wrap(data)

  defp calls(question) do
    calls =
      Repo.all(
        from(c in ToolCall,
          where: c.session_id == ^question.session_id and c.tool != "record_verdict",
          order_by: c.id
        )
      )

    count =
      Repo.aggregate(from(q in Question, where: q.session_id == ^question.session_id), :count)

    if count == 1 do
      calls
    else
      # Shared historical sessions are matched through the question's durable tool messages,
      # not a time window (questions may have run concurrently).
      messages =
        Repo.all(from(m in Message, where: m.question_id == ^question.id, order_by: m.id))

      uses = for m <- messages, b <- m.content, b["type"] == "tool_use", do: b
      results = for m <- messages, b <- m.content, b["type"] == "tool_result", do: b

      signatures =
        for use <- uses,
            result <- results,
            result["tool_use_id"] == use["id"],
            do: {use["name"], use["input"], decoded(result["content"])}

      {matched, _counts} = Enum.map_reduce(calls, Enum.frequencies(signatures), &match_call/2)
      Enum.reject(matched, &is_nil/1)
    end
  end

  defp match_call(call, counts) do
    signature = {call.tool, Map.delete(call.args, "session_id"), call.result}

    case Map.get(counts, signature, 0) do
      0 -> {nil, counts}
      count -> {call, Map.put(counts, signature, count - 1)}
    end
  end

  defp decoded(content) when is_binary(content) do
    case Jason.decode(content) do
      {:ok, value} -> value
      _ -> nil
    end
  end

  defp decoded(_), do: nil

  defp recap(%{"target_guid" => guid, "died_at_ms_into_fight" => ms, "pull_id" => pull}) do
    case Repo.get(DimEncounter, pull) do
      %{source_encounter_key: key} when is_binary(key) ->
        %{key: key, death: "death-#{guid}-#{ms}"}

      _ ->
        nil
    end
  end

  defp recap(_), do: nil

  def record(question, value, correction) do
    Analysis.call_tool("record_verdict", %{
      "session_id" => question.session_id,
      "question_id" => question.id,
      "answer" => String.slice(question.text, 0, 3000),
      "verdict" => value,
      "correction" => correction
    })
  end

  def parts(text), do: Regex.split(~r/(\[[^\]\n]+\])/, text, include_captures: true, trim: true)

  def citation?(part), do: String.starts_with?(part, "[") and String.ends_with?(part, "]")

  def citation_index(part, evidence) do
    Enum.find_index(evidence, &String.contains?(part, &1.tool))
  end

  def json(value), do: Jason.encode!(value, pretty: true)
end
