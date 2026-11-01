defmodule WeGoNextWeb.AnalysisFeatureTest do
  use WeGoNextWeb.FeatureCase, async: false
  alias WeGoNext.{Analysis, CombatLogFile}
  alias WeGoNext.Encounters.Encounter
  alias WeGoNext.Integration.Pages.AnalysisPage

  @question "Why did Kahnu-WyrmrestAccord and Sehrlangerspielername-WyrmrestAccord keep dying to Eternal Venom and Overwhelming Shadowflame Detonation?"
  @answer "Kahnu-WyrmrestAccord died to Eternal Venom on pull 1 [deaths].\n\nSehrlangerspielername-WyrmrestAccord took repeated hits from Overwhelming Shadowflame Detonation. Check positioning before the next pull [inference].\n\nA deliberately unbroken player name: #{String.duplicate("Longname", 22)}."

  test "ask Codex through the leased endpoint and show unknown subscription cost", %{
    session: browser
  } do
    fixture = WeGoNext.CodexFixture.start()
    old_screenshots = Application.get_env(:wallaby, :screenshot_dir)
    Application.put_env(:wallaby, :screenshot_dir, "/tmp/briefs/wgn-astra2-shots")
    Application.put_env(:we_go_next, :analysis_question_options, fixture.opts)

    on_exit(fn ->
      Application.put_env(:wallaby, :screenshot_dir, old_screenshots)
      Application.delete_env(:we_go_next, :analysis_question_options)
    end)

    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/WoWCombatLog-090626_190000.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    browser =
      browser
      |> AnalysisPage.desktop()
      |> AnalysisPage.navigate(%{log: log.id})
      |> AnalysisPage.ask("Why did Sszorak pull 5 wipe?", "gpt-6-astra")
      |> AnalysisPage.assert_answer("Offline probe answer.")
      |> AnalysisPage.assert_unknown_cost()
      |> AnalysisPage.assert_no_overflow()

    AnalysisPage.screenshot(browser, "codex_desktop")

    browser
    |> AnalysisPage.mobile()
    |> AnalysisPage.focus_answer()
    |> AnalysisPage.assert_unknown_cost()
    |> AnalysisPage.assert_no_overflow()
    |> AnalysisPage.screenshot("codex_mobile")
  end

  test "browse, ask, stream, reload and inspect dark desktop and narrow states", %{
    session: browser
  } do
    old_key = System.get_env("ANTHROPIC_API_KEY")
    old_screenshots = Application.get_env(:wallaby, :screenshot_dir)
    System.put_env("ANTHROPIC_API_KEY", "stub-not-a-secret")
    Application.put_env(:wallaby, :screenshot_dir, "/tmp/briefs/wgn-analysis-shots")

    Application.put_env(:we_go_next, :analysis_question_options,
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    Req.Test.set_req_test_to_shared()

    on_exit(fn ->
      Application.put_env(:wallaby, :screenshot_dir, old_screenshots)
      Application.delete_env(:we_go_next, :analysis_question_options)

      if old_key,
        do: System.put_env("ANTHROPIC_API_KEY", old_key),
        else: System.delete_env("ANTHROPIC_API_KEY")
    end)

    browser =
      browser
      |> AnalysisPage.desktop()
      |> AnalysisPage.navigate()
      |> AnalysisPage.ensure_page_loaded()

    browser |> AnalysisPage.assert_no_log() |> AnalysisPage.both_sizes("01_no_log")
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/WoWCombatLog-090626_190000.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    pull =
      Repo.insert!(%Encounter{
        combat_log_file_id: log.id,
        wow_encounter_id: "3176",
        name: "The Twin Fangs of the Devouring Abyss",
        difficulty_id: 15,
        group_size: 20,
        start_time: ~U[2026-09-06 23:00:00.000000Z],
        success: false,
        fight_time_ms: 180_000,
        start_byte: 0,
        end_byte: 100
      })

    browser
    |> AnalysisPage.navigate(%{log: "missing"})
    |> AnalysisPage.assert_no_log()
    |> AnalysisPage.both_sizes("01b_unavailable_log")

    browser = browser |> AnalysisPage.navigate(%{log: log.id}) |> AnalysisPage.assert_empty()
    AnalysisPage.both_sizes(browser, "02_empty_tree")
    owner = self()

    Req.Test.expect(__MODULE__, fn conn ->
      send(owner, {:model_waiting, self()})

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
              "delta" => %{"type" => "text_delta", "text" => @answer}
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

    browser = browser |> AnalysisPage.ask(@question) |> AnalysisPage.assert_running()
    assert_receive {:model_waiting, worker}, 5000
    AnalysisPage.both_sizes(browser, "03_running")

    browser
    |> AnalysisPage.tab("verdict")
    |> AnalysisPage.both_sizes("03b_running_verdict")
    |> AnalysisPage.tab("answer")

    [question] = Repo.all(Analysis.Question)

    Phoenix.PubSub.broadcast(
      WeGoNext.PubSub,
      Analysis.QuestionRunner.topic(question.id),
      {:analysis_question, question.id,
       {:text_delta, "The first evidence is arriving: Kahnu-WyrmrestAccord…"}}
    )

    browser
    |> AnalysisPage.assert_answer("The first evidence is arriving")
    |> AnalysisPage.both_sizes("04_streaming")

    send(worker, :finish)
    browser = browser |> AnalysisPage.assert_answer(@answer)
    browser |> AnalysisPage.assert_no_overflow() |> AnalysisPage.both_sizes("05_answered")

    browser =
      browser
      |> AnalysisPage.navigate(%{log: log.id, question: question.id})
      |> AnalysisPage.assert_answer(@answer)

    AnalysisPage.both_sizes(browser, "06_reloaded")

    dim =
      Repo.insert!(%WeGoNext.Gold.DimEncounter{
        source_head_sha256: String.duplicate("a", 64),
        source_encounter_key: "review-recap",
        source_file_path: log.file_path,
        wow_encounter_id: "3176",
        name: "The Twin Fangs of the Devouring Abyss",
        difficulty_id: 15,
        difficulty_name: "Heroic",
        group_size: 20,
        start_time: ~U[2026-09-06 23:00:00.000000Z],
        end_time: ~U[2026-09-06 23:03:00.000000Z],
        fight_time_ms: 180_000,
        start_byte: 0,
        end_byte: 100,
        success: false
      })

    %WeGoNext.Silver.Death{}
    |> WeGoNext.Silver.Death.changeset(%{
      encounter_dim_id: dim.id,
      target_guid: "Player-Kahnu",
      died_at_ms_into_fight: 10_000,
      killing_blow_spell_id: 101,
      killing_blow_source_guid: "Creature-Boss",
      damage_recap: []
    })
    |> Repo.insert!()

    {:ok, _} = WeGoNext.Documents.generate_for_encounter(dim.id)

    for cursor <- [nil, "page2"] do
      Repo.insert!(%Analysis.ToolCall{
        session_id: question.session_id,
        tool: "deaths",
        args: %{"pulls" => [41], "cursor" => cursor},
        result: %{
          "data" => [
            %{
              "player_name" => "Sehrlangerspielername-WyrmrestAccord",
              "target_guid" => "Player-Kahnu",
              "died_at_ms_into_fight" => 10_000,
              "pull_id" => dim.id,
              "timestamp" => "2026-09-06T23:00:10Z",
              "byte_offset" => 123_456,
              "spell_name" => "Overwhelming Shadowflame Detonation"
            }
          ],
          "evidence" => [%{"timestamp" => "2026-09-06T23:00:10Z", "byte_offset" => 123_456}],
          "truncated" => cursor == nil
        },
        result_size: 500,
        duration_ms: 1,
        called_at: DateTime.utc_now()
      })
    end

    browser
    |> AnalysisPage.navigate(%{log: log.id, question: question.id})
    |> AnalysisPage.review_shots()

    browser = browser |> AnalysisPage.mobile() |> AnalysisPage.assert_no_overflow()
    AnalysisPage.screenshot(browser, "07_narrow_tree")
    browser |> AnalysisPage.focus_answer() |> AnalysisPage.screenshot("07b_narrow_answer")

    stopped =
      Repo.insert!(%Analysis.Question{
        session_id: question.session_id,
        scope: question.scope,
        text: "Why did the request stop?",
        model: question.model,
        state: "failed",
        error: "Messages API HTTP 429"
      })

    browser
    |> AnalysisPage.desktop()
    |> AnalysisPage.navigate(%{log: log.id, question: stopped.id})
    |> AnalysisPage.assert_stopped()
    |> AnalysisPage.both_sizes("08_stopped")

    boss_scope = %{"log" => log.id, "boss" => pull.name}

    Repo.insert!(%Analysis.Question{
      session_id: question.session_id,
      scope: boss_scope,
      text: "Which mistakes repeated on this encounter?",
      model: question.model,
      state: "answered",
      answer: "Encounter-wide answer [inference]."
    })

    pull_question =
      Repo.insert!(%Analysis.Question{
        session_id: question.session_id,
        scope: Map.put(boss_scope, "pull_number", 1),
        text: "What killed us on this pull?",
        model: question.model,
        state: "answered",
        answer: "Eternal Venom killed Kahnu-WyrmrestAccord on pull 1 [deaths]."
      })

    browser
    |> AnalysisPage.navigate(%{log: log.id, question: pull_question.id})
    |> AnalysisPage.assert_answer("Eternal Venom killed Kahnu-WyrmrestAccord")
    |> AnalysisPage.assert_no_overflow()
    |> AnalysisPage.both_sizes("09_scoped_tree")

    browser
    |> AnalysisPage.navigate(%{log: log.id, scope: "pull:#{pull.id}"})
    |> AnalysisPage.picker_shots()

    Req.Test.expect(__MODULE__, fn conn ->
      events = [
        %{"type" => "message_start", "message" => %{"usage" => %{}}},
        %{
          "type" => "content_block_start",
          "index" => 0,
          "content_block" => %{
            "type" => "text",
            "text" => "Inference: check defensive use before attributing this death."
          }
        },
        %{"type" => "message_delta", "delta" => %{"stop_reason" => "end_turn"}, "usage" => %{}},
        %{"type" => "message_stop"}
      ]

      Plug.Conn.send_resp(
        conn,
        200,
        Enum.map_join(events, "", &("data: " <> Jason.encode!(&1) <> "\n\n"))
      )
    end)

    browser
    |> AnalysisPage.follow_up_shots(
      "Which deaths could Sehrlangerspielername-WyrmrestAccord and Kahnu-WyrmrestAccord have avoided before Overwhelming Shadowflame Detonation?"
    )

    Req.Test.verify!()
  end
end
