defmodule WeGoNextWeb.AnalysisLimitsTest do
  use WeGoNextWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias WeGoNext.{Analysis, CombatLogFile, Repo}
  alias WeGoNext.Analysis.QuestionLifecycle

  setup do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/limits.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})
    %{log: log, session: session}
  end

  test "running and stopped controls reflect the checked lifecycle", %{
    conn: conn,
    log: log,
    session: session
  } do
    for {state, overrides, selector} <- [
          {"thinking", %{}, "#cancel-question"},
          {"failed", %{}, "#retry-question"},
          {"limit_hit", %{"limit_reason" => "session_spend"}, "#continue-question"},
          {"limit_hit", %{"limit_reason" => "time", "tool_in_flight" => true},
           "#continue-question[disabled]"}
        ] do
      question = insert_question(session, state, overrides)
      {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{question.id}")
      assert has_element?(view, selector)
      assert has_element?(view, "#analysis-budget", "$50.00 night cap")
    end
  end

  test "Continue cannot raise the night cap or be used twice", %{
    conn: conn,
    log: log,
    session: session
  } do
    for overrides <- [%{"limit_reason" => "night_spend"}, %{"raised" => true}] do
      question = insert_question(session, "limit_hit", overrides)
      {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{question.id}")
      refute has_element?(view, "#continue-question")
      assert has_element?(view, "#question-stop", "trail")
    end
  end

  test "subscription questions are explicitly excluded rather than priced at zero", %{
    conn: conn,
    log: log,
    session: session
  } do
    question =
      insert_question(session, "limit_hit", %{
        "regime" => "question",
        "cap" => 1000,
        "token_used" => 1000
      })

    question |> Ecto.Changeset.change(model: "gpt-6-astra") |> Repo.update!()
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{question.id}")
    assert has_element?(view, "#analysis-budget", "Excluded from the API night cap")
    assert has_element?(view, "#analysis-budget", "cost is unknown")
  end

  defp insert_question(session, state, overrides) do
    lifecycle =
      QuestionLifecycle.initial() |> Jason.encode!() |> Jason.decode!() |> Map.merge(overrides)

    Repo.insert!(%Analysis.Question{
      session_id: session.id,
      scope: %{"log" => session.combat_log_file_id},
      model: session.model,
      text: "Why did we wipe?",
      state: state,
      lifecycle: lifecycle,
      error: if(state == "failed", do: "Messages API HTTP 429")
    })
  end
end
