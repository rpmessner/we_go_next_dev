defmodule WeGoNextWeb.AnalysisMarkdownFeatureTest do
  use WeGoNextWeb.FeatureCase, async: false
  alias WeGoNext.{Analysis, CombatLogFile}
  alias WeGoNext.Integration.Pages.AnalysisPage

  @answer File.read!(Path.expand("../fixtures/analysis/sszorak_pull_5.md", __DIR__))

  test "saved answer and live partial Markdown stay readable at desktop and 390px", %{
    session: browser
  } do
    old_screenshots = Application.get_env(:wallaby, :screenshot_dir)
    Application.put_env(:wallaby, :screenshot_dir, "/tmp/briefs/wgn-markdown-shots")
    on_exit(fn -> Application.put_env(:wallaby, :screenshot_dir, old_screenshots) end)
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/WoWCombatLog-090626_190000.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})

    question =
      Repo.insert!(%Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id},
        text: "What went wrong first on Sszorak pull 5?",
        model: session.model,
        state: "writing",
        answer: ""
      })

    for tool <- ~w(wipe_cause deaths log_events failures) do
      Repo.insert!(%Analysis.ToolCall{
        session_id: session.id,
        tool: tool,
        result_size: 100,
        duration_ms: 1,
        args: %{},
        result: %{"data" => [%{"player_name" => "Kahnu", "pull_id" => 5}]},
        called_at: DateTime.utc_now()
      })
    end

    browser =
      browser
      |> AnalysisPage.desktop()
      |> AnalysisPage.navigate(%{log: log.id, question: question.id})
      |> AnalysisPage.assert_writing()

    partial = @answer |> String.split("2. **Mutilate") |> hd()
    partial = partial <> "2. **Mutilate hits"

    Phoenix.PubSub.broadcast(
      WeGoNext.PubSub,
      Analysis.QuestionRunner.topic(question.id),
      {:analysis_question, question.id, {:text_delta, partial}}
    )

    browser
    |> AnalysisPage.assert_answer("**Mutilate hits")
    |> AnalysisPage.assert_markdown_answer()
    |> AnalysisPage.both_sizes("markdown_streaming")
    |> AnalysisPage.markdown_streaming_tail_shots()

    question |> change(state: "answered", answer: @answer) |> Repo.update!()

    Phoenix.PubSub.broadcast(
      WeGoNext.PubSub,
      Analysis.QuestionRunner.topic(question.id),
      {:analysis_question, question.id, :updated}
    )

    browser =
      browser
      |> AnalysisPage.assert_answer("plan a raid cooldown")
      |> AnalysisPage.assert_markdown_answer()

    AnalysisPage.both_sizes(browser, "markdown_answered")
    AnalysisPage.markdown_detail_shots(browser)

    browser
    |> AnalysisPage.mobile()
    |> AnalysisPage.inspect_markdown_citation()
    |> AnalysisPage.focus_inspector()
    |> AnalysisPage.assert_no_overflow()
    |> AnalysisPage.screenshot("markdown_citation_390")
  end
end
