defmodule WeGoNextWeb.AnalysisLimitsFeatureTest do
  use WeGoNextWeb.FeatureCase, async: false
  alias WeGoNext.{Analysis, CombatLogFile}
  alias WeGoNext.Analysis.QuestionLifecycle
  alias WeGoNext.Integration.Pages.{AnalysisPage, AnalysisLimitsPage}

  setup do
    old_models = Application.get_env(:we_go_next, :analysis_models)
    old_options = Application.get_env(:we_go_next, :analysis_question_options)
    old_shots = Application.get_env(:wallaby, :screenshot_dir)

    Application.put_env(:we_go_next, :analysis_models, %{
      "claude-opus-5-5" => WeGoNext.Support.LimitsProvider,
      "gpt-6-astra" => WeGoNext.Analysis.Codex
    })

    Application.put_env(:we_go_next, :analysis_question_options, test_owner: self())
    Application.put_env(:wallaby, :screenshot_dir, "/tmp/briefs/wgn-limits-shots")

    on_exit(fn ->
      restore(:we_go_next, :analysis_models, old_models)
      restore(:we_go_next, :analysis_question_options, old_options)
      restore(:wallaby, :screenshot_dir, old_shots)
    end)

    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/WoWCombatLog-090626_190000.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    %{log: log}
  end

  test "Cancel, Retry and Continue operate on the real runner, with narrow-screen evidence", %{
    session: browser,
    log: log
  } do
    browser = browser |> AnalysisPage.desktop() |> AnalysisPage.navigate(%{log: log.id})

    browser =
      browser
      |> AnalysisPage.ask("Why did we wipe?")
      |> AnalysisPage.assert_running()

    assert_receive {:limits_request, _}, 5000

    browser
    |> AnalysisLimitsPage.shots("running")
    |> AnalysisLimitsPage.cancel()
    |> AnalysisLimitsPage.assert_text("Cancelled by you.")
    |> AnalysisPage.reload()
    |> AnalysisPage.assert_answer("Partial finding")
    |> AnalysisLimitsPage.shots("cancelled")

    browser = browser |> AnalysisPage.ask("What failed?") |> AnalysisPage.assert_running()
    assert_receive {:limits_request, worker}, 5000
    send(worker, :fail)

    browser =
      browser
      |> AnalysisLimitsPage.assert_text("Stubbed API error")
      |> AnalysisLimitsPage.shots("failed")
      |> AnalysisLimitsPage.retry()
      |> AnalysisPage.assert_running()

    assert_receive {:limits_request, retry_worker}, 5000
    browser |> AnalysisLimitsPage.assert_no_error() |> AnalysisLimitsPage.shots("retry_running")
    send(retry_worker, :finish)
    browser |> AnalysisPage.assert_answer("Completed finding")

    Application.put_env(:we_go_next, :analysis_question_options,
      test_owner: self(),
      timeout_ms: 100
    )

    browser = browser |> AnalysisPage.ask("What remains?")
    assert_receive {:limits_request, _}, 5000

    browser =
      browser
      |> AnalysisLimitsPage.assert_text("Stopped at the 10-minute time limit.")
      |> AnalysisLimitsPage.shots("time_limit")

    Application.put_env(:we_go_next, :analysis_question_options, test_owner: self())
    browser = browser |> AnalysisLimitsPage.continue() |> AnalysisPage.assert_running()
    assert_receive {:limits_request, continued}, 5000

    browser
    |> AnalysisLimitsPage.assert_text("$10.00 session cap")
    |> AnalysisLimitsPage.shots("continued_running")

    send(continued, :finish)
    browser |> AnalysisPage.assert_answer("Completed finding")
  end

  test "an orphaned draft shows its failure reason instead of Starting and can Retry", %{
    session: browser,
    log: log
  } do
    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})

    question =
      Repo.insert!(%Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id},
        model: session.model,
        text: "Why did the question never start?"
      })

    :ok = Analysis.QuestionRunner.recover_orphans()

    browser =
      browser
      |> AnalysisPage.navigate(%{log: log.id, question: question.id})
      |> AnalysisPage.assert_stopped()
      |> AnalysisLimitsPage.assert_text(
        "Analysis interrupted by a process restart; Retry to resume"
      )
      |> AnalysisLimitsPage.assert_text("Analysis failed. You can Retry explicitly.")
      |> AnalysisLimitsPage.shots("draft_start_failed")
      |> AnalysisLimitsPage.retry()
      |> AnalysisPage.assert_running()

    assert_receive {:limits_request, worker}, 5000
    send(worker, :finish)
    browser |> AnalysisPage.assert_answer("Completed finding")
  end

  test "every stopped control state fits desktop and 390px", %{session: browser, log: log} do
    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})

    for {name, changes} <- [
          {"session_spend", %{limit_reason: "session_spend", spend_microusd: 5_000_000}},
          {"requests", %{limit_reason: "requests", requests: 40}},
          {"tool_wait", %{limit_reason: "time", tool_in_flight: true, tool_calls: 1}},
          {"continue_used",
           %{limit_reason: "time", raised: true, cap: 80, spend_cap_microusd: 10_000_000}},
          {"night_spend", %{limit_reason: "night_spend", spend_microusd: 50_000_000}}
        ] do
      ctx = Map.merge(QuestionLifecycle.initial(), changes)
      question = insert_question(session, ctx, "claude-opus-5-5")

      page =
        browser
        |> AnalysisPage.navigate(%{log: log.id, question: question.id})
        |> AnalysisLimitsPage.assert_text("evidence trail are kept")

      if name == "tool_wait", do: AnalysisLimitsPage.assert_waiting(page)
      AnalysisLimitsPage.shots(page, name)
    end

    ctx = %{
      QuestionLifecycle.initial(regime: :question, token_budget: 1000)
      | token_used: 1000,
        limit_reason: "tokens"
    }

    question = insert_question(session, ctx, "gpt-6-astra")

    browser
    |> AnalysisPage.navigate(%{log: log.id, question: question.id})
    |> AnalysisLimitsPage.assert_text("Excluded from the API night cap")
    |> AnalysisLimitsPage.shots("subscription_tokens")
  end

  defp insert_question(session, ctx, model) do
    Repo.insert!(%Analysis.Question{
      session_id: session.id,
      scope: %{"log" => session.combat_log_file_id},
      model: model,
      text: "Why did the group keep failing this mechanic?",
      state: "limit_hit",
      lifecycle: ctx,
      answer: "Partial finding [inference]."
    })
  end

  defp restore(app, key, nil), do: Application.delete_env(app, key)
  defp restore(app, key, value), do: Application.put_env(app, key, value)
end
