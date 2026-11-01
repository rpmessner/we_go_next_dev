defmodule WeGoNextWeb.AnalysisAnswerTest do
  use WeGoNextWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias WeGoNext.{Analysis, CombatLogFile, Repo}

  setup do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/answer.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})

    question =
      Repo.insert!(%Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id},
        text: "Why?",
        model: session.model,
        state: "answered",
        answer: "Check [Sszorak pull 1, 0:10, deaths]."
      })

    dim =
      Repo.insert!(%WeGoNext.Gold.DimEncounter{
        source_head_sha256: String.duplicate("a", 64),
        source_encounter_key: "answer-recap",
        wow_encounter_id: "3176",
        name: "Sszorak",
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
        session_id: session.id,
        tool: "deaths",
        result_size: 400,
        duration_ms: 1,
        args: %{"pulls" => [41], "cursor" => cursor},
        result: %{
          "data" => [
            %{
              "death_id" => 7,
              "target_guid" => "Player-Kahnu",
              "died_at_ms_into_fight" => 10_000,
              "player_name" => "Kahnu",
              "pull_id" => dim.id
            }
          ],
          "evidence" => [
            %{"pull_id" => 41, "timestamp" => "2026-09-06T23:00:00Z", "byte_offset" => 1234}
          ],
          "truncated" => cursor == nil
        },
        called_at: DateTime.utc_now()
      })
    end

    %{log: log, question: question}
  end

  @saved_answer File.read!(Path.expand("../../fixtures/analysis/sszorak_pull_5.md", __DIR__))

  test "saved Sszorak answer renders Markdown and keeps nested citations inspectable", %{
    conn: conn,
    log: log,
    question: q
  } do
    q |> Ecto.Changeset.change(answer: @saved_answer) |> Repo.update!()
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")
    assert has_element?(view, "#analysis-answer p strong", "Kahnu")
    assert has_element?(view, "#analysis-answer ol > li strong", "2:35, Kahnu dies.")
    assert has_element?(view, "#analysis-answer ol ul li", "three Viscous Cyst ticks")
    assert has_element?(view, "#analysis-answer li button", "2:26–2:35, deaths")
    view |> element("#analysis-answer li button", "2:26–2:35, deaths") |> render_click()
    assert has_element?(view, "#evidence-inspector", "1234")
  end

  test "streamed Markdown prefixes stay safe and complete emphasis becomes a citation button", %{
    conn: conn,
    log: log,
    question: q
  } do
    q |> Ecto.Changeset.change(state: "writing", answer: "") |> Repo.update!()
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")

    for text <- [
          "## Findings\n\n1. **Check ",
          "[Sszorak pull 1, deaths]",
          "**\n   - ",
          "*position* and `cooldown`."
        ] do
      send(view.pid, {:analysis_question, q.id, {:text_delta, text}})
      assert render(view) =~ "analysis-answer"
    end

    assert has_element?(view, "#analysis-answer h2", "Findings")
    assert has_element?(view, "#analysis-answer strong button", "deaths")
    assert has_element?(view, "#analysis-answer li em", "position")
    assert has_element?(view, "#analysis-answer code", "cooldown")
    view |> element("#analysis-answer strong button") |> render_click()
    assert has_element?(view, "#evidence-inspector", "1234")
  end

  test "model HTML and Markdown attributes cannot create active page content", %{
    conn: conn,
    log: log,
    question: q
  } do
    text =
      "# Heading\n\n<script>alert(1)</script>\n\n<strong onclick=\"evil()\">unsafe</strong>\n\n[click](javascript:alert(1)) ![tracking](https://evil.invalid/image)\n\n**safe**{: onclick=\"evil()\"}\n\nUnmatched [unknown_tool] and **unfinished"

    q |> Ecto.Changeset.change(answer: text) |> Repo.update!()
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")
    assert has_element?(view, "#analysis-answer h1", "Heading")
    assert has_element?(view, "#analysis-answer", "**unfinished")

    refute has_element?(
             view,
             "#analysis-answer script, #analysis-answer img, #analysis-answer [onclick], #analysis-answer a"
           )

    refute has_element?(view, "#analysis-answer button", "unknown_tool")
  end

  test "answer tabs expose recorded evidence and grouped coverage", %{
    conn: conn,
    log: log,
    question: q
  } do
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")
    assert has_element?(view, "[role=tab]", "Evidence")
    view |> element("#tab-checked") |> render_click()
    assert has_element?(view, "#analysis-checked", "2 pages")
    assert has_element?(view, "#analysis-checked", "deaths")
    view |> element("#tab-evidence") |> render_click()
    view |> element("#evidence-0") |> render_click()
    assert has_element?(view, "#evidence-inspector", "1234")
    assert has_element?(view, "#evidence-inspector", "2026-09-06")
    view |> element("#close-inspector") |> render_click()
    refute has_element?(view, "#evidence-inspector")
  end

  test "a citation offers recorded Death Recap jumps inside its inspector", %{
    conn: conn,
    log: log,
    question: q
  } do
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")
    view |> element("#analysis-answer button") |> render_click()
    assert has_element?(view, "#evidence-inspector", "1234")

    assert has_element?(
             view,
             "#evidence-inspector a[href$='#death-Player-Kahnu-10000']",
             "Open Death Recap"
           )
  end

  test "Death Recap jump targets the death and returns to the same answer", %{
    conn: conn,
    log: log,
    question: q
  } do
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")
    view |> element("#tab-evidence") |> render_click()
    assert has_element?(view, "a[href$='#death-Player-Kahnu-10000']", "Open Death Recap")

    {:ok, recap, _} =
      live(conn, "/encounters/answer-recap?tab=deaths&answer=#{q.id}&log=#{log.id}")

    assert has_element?(recap, "#death-Player-Kahnu-10000")

    assert has_element?(
             recap,
             "#back-to-answer a[href='/analysis?log=#{log.id}&question=#{q.id}']"
           )
  end

  test "shared historical sessions do not multiply a question's identical Tool checks", %{
    question: q
  } do
    [first, _second] = Repo.all(Analysis.ToolCall)

    Repo.insert!(%Analysis.Question{
      session_id: q.session_id,
      scope: q.scope,
      text: "Another question",
      model: q.model,
      state: "answered",
      answer: "Other answer"
    })

    Repo.insert!(%Analysis.Message{
      session_id: q.session_id,
      question_id: q.id,
      role: "assistant",
      content: [
        %{"type" => "tool_use", "id" => "one-check", "name" => "deaths", "input" => first.args}
      ]
    })

    Repo.insert!(%Analysis.Message{
      session_id: q.session_id,
      question_id: q.id,
      role: "user",
      content: [
        %{
          "type" => "tool_result",
          "tool_use_id" => "one-check",
          "content" => Jason.encode!(first.result)
        }
      ]
    })

    duplicate = first |> Map.from_struct() |> Map.drop([:id, :__meta__])
    Repo.insert!(struct(Analysis.ToolCall, duplicate))
    review = Analysis.AnswerReview.load(q)
    assert length(review.calls) == 1
    assert length(hd(review.groups).pages) == 1
  end

  test "operator verdict is durably linked to this question", %{conn: conn, log: log, question: q} do
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")
    view |> element("#tab-verdict") |> render_click()

    view
    |> form("#answer-verdict", verdict: %{correction: "Feign Death, not a death"})
    |> render_submit(%{"verdict" => %{"value" => "wrong"}})

    assert has_element?(view, "#analysis-verdict", "Verdict recorded")
    verdict = Repo.one!(Analysis.Verdict)
    assert Map.get(verdict, :question_id) == q.id
    assert verdict.correction == "Feign Death, not a death"
    assert Analysis.get_question(q.id).state == "judged"
  end
end
