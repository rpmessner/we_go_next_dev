defmodule WeGoNextWeb.AnalysisLiveTest do
  use WeGoNextWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias WeGoNext.{Analysis, CombatLogFile, Repo}

  setup do
    old_key = System.get_env("ANTHROPIC_API_KEY")
    System.put_env("ANTHROPIC_API_KEY", "stub-not-a-secret")

    Application.put_env(:we_go_next, :analysis_question_options,
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    Req.Test.set_req_test_to_shared()

    on_exit(fn ->
      Application.delete_env(:we_go_next, :analysis_question_options)

      if old_key,
        do: System.put_env("ANTHROPIC_API_KEY", old_key),
        else: System.delete_env("ANTHROPIC_API_KEY")
    end)

    :ok
  end

  test "Analysis is reachable from navigation and explains a missing active log", %{conn: conn} do
    {:ok, view, _} = live(conn, "/analysis")
    assert has_element?(view, "h1", "Analysis")
    assert has_element?(view, "#analysis-no-log", "Choose an imported log")
    refute has_element?(view, "#ask-question")
  end

  test "Ask starts the real runner, shows progress and streams only the selected question", %{
    conn: conn
  } do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/running.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    owner = self()

    Req.Test.expect(__MODULE__, fn conn ->
      send(owner, {:request_started, self()})

      receive do
        :finish ->
          events = [
            %{"type" => "message_start", "message" => %{"usage" => %{"input_tokens" => 10}}},
            %{
              "type" => "content_block_start",
              "index" => 0,
              "content_block" => %{"type" => "text", "text" => ""}
            },
            %{
              "type" => "content_block_delta",
              "index" => 0,
              "delta" => %{"type" => "text_delta", "text" => "Kahnu died to Mutilate [deaths]."}
            },
            %{
              "type" => "message_delta",
              "delta" => %{"stop_reason" => "end_turn"},
              "usage" => %{"output_tokens" => 10}
            },
            %{"type" => "message_stop"}
          ]

          Plug.Conn.send_resp(
            conn,
            200,
            Enum.map_join(events, "", &("data: " <> Jason.encode!(&1) <> "\n\n"))
          )
      end
    end)

    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}")

    view
    |> form("#ask-question", question: %{text: "Why did we wipe?", model: "claude-opus-5-5"})
    |> render_submit()

    assert_receive {:request_started, worker}, 5000
    [question] = Repo.all(Analysis.Question)
    # The request is blocked at the HTTP boundary, not a fake QuestionRunner.
    assert has_element?(view, "#analysis-progress", "Examining the log")
    send(view.pid, {:analysis_question, question.id, {:text_delta, "A streamed sentence"}})
    assert has_element?(view, "#analysis-answer", "A streamed sentence")
    send(view.pid, {:analysis_question, Ecto.UUID.generate(), {:text_delta, "unrelated"}})
    refute has_element?(view, "#analysis-answer", "unrelated")
    Analysis.subscribe_question(question.id)
    send(worker, :finish)
    await_answer(question.id)
    assert has_element?(view, "#analysis-answer", "Kahnu died to Mutilate [deaths].")
    {:ok, restored, _} = live(conn, "/analysis?log=#{log.id}&question=#{question.id}")
    assert has_element?(restored, "#analysis-progress", "Answered")
    assert has_element?(restored, "#analysis-answer", "Kahnu died to Mutilate [deaths].")
    Req.Test.verify!()
  end

  defp await_answer(id) do
    receive do
      {:analysis_question, ^id, {:answer, _}} -> :ok
      {:analysis_question, ^id, _} -> await_answer(id)
    after
      5000 -> flunk("Question did not answer")
    end
  end

  test "questions live under their night, encounter or pull scope and another log cannot leak in",
       %{conn: conn} do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/tree.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    pull =
      Repo.insert!(%WeGoNext.Encounters.Encounter{
        combat_log_file_id: log.id,
        wow_encounter_id: "3176",
        name: "Sszorak",
        start_time: ~U[2026-09-06 23:00:00.000000Z],
        success: false,
        difficulty_id: 15,
        group_size: 20,
        start_byte: 0,
        end_byte: 10
      })

    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})

    boss =
      Repo.insert!(%Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id, "boss" => "Sszorak"},
        text: "How did this boss go?",
        model: session.model,
        state: "answered",
        answer: "Boss answer"
      })

    scoped =
      Repo.insert!(%Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id, "boss" => "Sszorak", "pull_number" => 1},
        text: "Why this pull?",
        model: session.model,
        state: "answered",
        answer: "Pull answer"
      })

    other_log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/other-night.txt",
        last_parsed_at: ~U[2026-09-07 23:00:00Z]
      })

    {:ok, other_session} = Analysis.start_session(%{"log" => to_string(other_log.id)})

    other =
      Repo.insert!(%Analysis.Question{
        session_id: other_session.id,
        scope: %{"log" => other_log.id},
        text: "Other night?",
        model: session.model,
        state: "answered",
        answer: "Do not leak"
      })

    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{scoped.id}")
    assert has_element?(view, "[data-scope='boss:Sszorak'] #question-#{boss.id}")
    assert has_element?(view, "[data-scope='pull:#{pull.id}'] #question-#{scoped.id}")
    assert has_element?(view, "#selected-question", "Pull 1 · wipe")
    refute has_element?(view, "#question-#{other.id}")
    view |> element("#question-#{boss.id}") |> render_click()
    assert has_element?(view, "#analysis-answer", "Boss answer")
    refute has_element?(view, "#analysis-answer", "Pull answer")
    {:ok, isolated, _} = live(conn, "/analysis?log=#{log.id}&question=#{other.id}")
    refute has_element?(isolated, "#analysis-answer")
  end

  test "an unavailable log has a real empty selection and can be replaced", %{conn: conn} do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/available.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    {:ok, view, _} = live(conn, "/analysis?log=missing")

    assert has_element?(
             view,
             "#analysis-log option[selected][value='']",
             "Choose an imported log"
           )

    render_change(view, "select_log", %{"log" => to_string(log.id)})
    assert has_element?(view, "#ask-question")
  end

  test "without a displayed log the newest raid night is chosen across month boundaries", %{
    conn: conn
  } do
    WeGoNext.FileWatcher.clear_display()
    user = WeGoNext.Accounts.get_or_create_default_user()

    Repo.insert!(%CombatLogFile{
      user_id: user.id,
      file_path: "/WoWCombatLog-090626_190000.txt",
      last_parsed_at: ~U[2026-10-31 23:00:00Z]
    })

    newest =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/WoWCombatLog-100126_190000.txt",
        last_parsed_at: ~U[2026-10-01 23:00:00Z]
      })

    {:ok, view, _} = live(conn, "/analysis")
    assert has_element?(view, "#analysis-log option[selected][value='#{newest.id}']")
  end

  test "the top-level entry uses the displayed log rather than silently switching to the newest night",
       %{conn: conn} do
    user = WeGoNext.Accounts.get_or_create_default_user()

    active =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/WoWCombatLog-090626_190000.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    Repo.insert!(%CombatLogFile{
      user_id: user.id,
      file_path: "/WoWCombatLog-090726_190000.txt",
      last_parsed_at: ~U[2026-09-07 23:00:00Z]
    })

    :ok = WeGoNext.FileWatcher.display(active)
    on_exit(fn -> WeGoNext.FileWatcher.clear_display() end)
    {:ok, view, _} = live(conn, "/analysis")
    assert has_element?(view, "#analysis-log option[selected][value='#{active.id}']")
  end

  test "saved encounter questions remain in the tree even when that encounter has no current pulls",
       %{conn: conn} do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/saved.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})

    question =
      Repo.insert!(%Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id, "boss" => "Sszorak"},
        text: "Saved question",
        model: session.model,
        state: "answered",
        answer: "Saved answer"
      })

    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{question.id}")
    assert has_element?(view, "[data-scope='boss:Sszorak'] #question-#{question.id}")
    assert has_element?(view, "#analysis-answer", "Saved answer")
  end

  test "blank questions and unchosen models never start a process", %{conn: conn} do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/validation.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}")
    render_submit(view, "ask", %{"question" => %{"text" => "  ", "model" => "claude-opus-5-5"}})
    assert has_element?(view, "#question-error", "Enter a question")
    render_submit(view, "ask", %{"question" => %{"text" => "Why?", "model" => ""}})
    assert has_element?(view, "#question-error", "Choose a model")
    assert Repo.all(Analysis.Question) == []
  end

  test "persisted answers restore in the log tree, with only the selected answer visible", %{
    conn: conn
  } do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/WoWCombatLog-090626_190000.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})

    one =
      Repo.insert!(%Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id},
        text: "Why did we wipe?",
        model: session.model,
        state: "answered",
        answer: "Kahnu died to Mutilate [deaths]."
      })

    Repo.insert!(%Analysis.Question{
      session_id: session.id,
      scope: %{"log" => log.id},
      text: "Who improved?",
      model: session.model,
      state: "answered",
      answer: "A different answer."
    })

    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{one.id}")
    assert has_element?(view, "#question-tree", "Who improved?")
    assert has_element?(view, "#analysis-answer", "Kahnu died to Mutilate [deaths].")
    refute has_element?(view, "#analysis-answer", "A different answer.")
  end
end
