defmodule WeGoNext.Analysis.Budget do
  @moduledoc "Reported API spend only. A night is the imported log selected on Analysis, not a UTC day."
  import Ecto.Query
  alias WeGoNext.Analysis.{Message, Question, Session}
  alias WeGoNext.Repo

  @session_cap 5_000_000
  @night_cap 50_000_000

  def session_cap, do: @session_cap
  def night_cap, do: @night_cap

  # Standard Opus 5.5 USD/MTok, checked 2026-11-01:
  # https://platform.claude.com/docs/en/about-claude/pricing
  # Input $4, output $20, 1h writes $8, 5m writes $5, reads $0.20.
  # Integer microdollars, rounding up once per cumulative request report.
  def cost(usage) do
    writes = usage["cache_creation"]

    creation =
      if is_map(writes),
        do:
          tokens(writes, "ephemeral_1h_input_tokens") * 8 +
            tokens(writes, "ephemeral_5m_input_tokens") * 5,
        else: tokens(usage, "cache_creation_input_tokens") * 8

    tokens(usage, "input_tokens") * 4 + tokens(usage, "output_tokens") * 20 + creation +
      div(tokens(usage, "cache_read_input_tokens") + 4, 5)
  end

  defp tokens(usage, key), do: max(Map.get(usage, key, 0) || 0, 0)

  def reason(ctx, session_used, night_used) do
    cond do
      ctx.regime == :question -> nil
      night_used >= @night_cap -> "night_spend"
      session_used >= ctx.spend_cap_microusd -> "session_spend"
      ctx.requests >= ctx.cap -> "requests"
      true -> nil
    end
  end

  def summary(session) do
    rows =
      Repo.all(
        from(q in Question,
          join: s in Session,
          on: s.id == q.session_id,
          where: s.combat_log_file_id == ^session.combat_log_file_id,
          select: {q.id, q.session_id, q.model, q.lifecycle}
        )
      )

    ids = for {id, _, model, ctx} <- rows, not subscription?(model, ctx), do: id

    transcript_costs =
      Repo.all(
        from(m in Message,
          where: m.question_id in ^ids and m.role == "assistant",
          select: {m.question_id, m.usage}
        )
      )
      |> Enum.reduce(%{}, fn {id, usage}, acc ->
        Map.update(acc, id, cost(usage), &(&1 + cost(usage)))
      end)

    Enum.reduce(rows, %{session: 0, night: 0, excluded: 0}, fn {question_id, id, model, ctx},
                                                               acc ->
      if subscription?(model, ctx) do
        %{acc | excluded: acc.excluded + 1}
      else
        spent = max(ctx["spend_microusd"] || 0, transcript_costs[question_id] || 0)

        %{
          acc
          | night: acc.night + spent,
            session: acc.session + if(id == session.id, do: spent, else: 0)
        }
      end
    end)
  end

  defp subscription?(model, ctx),
    do: ctx["regime"] == "question" or WeGoNext.Analysis.Provider.regime(model) == :question

  def question_spend(question) do
    transcript =
      Repo.all(
        from(m in Message,
          where: m.question_id == ^question.id and m.role == "assistant",
          select: m.usage
        )
      )

    max(question.lifecycle["spend_microusd"] || 0, Enum.sum(Enum.map(transcript, &cost/1)))
  end

  def for_question(question), do: summary(Repo.get!(Session, question.session_id))
  def dollars(microusd), do: :erlang.float_to_binary(microusd / 1_000_000, decimals: 2)
end
