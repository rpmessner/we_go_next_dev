defmodule WeGoNextWeb.AnalysisPickerTest do
  use WeGoNextWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias WeGoNext.{Analysis, CombatLogFile, Repo}

  setup do
    Application.put_env(:we_go_next, :analysis_question_options,
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    Req.Test.set_req_test_to_shared()
    owner = self()

    Req.Test.stub(__MODULE__, fn conn ->
      send(owner, :unexpected_model_call)
      Plug.Conn.send_resp(conn, 500, "Unexpected model request")
    end)

    on_exit(fn -> Application.delete_env(:we_go_next, :analysis_question_options) end)
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/picker.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    %{log: log}
  end

  test "picker offers the eight research questions and free text", %{conn: conn, log: log} do
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}")
    view |> element("#open-question-picker") |> render_click()
    assert view |> element("#question-picker") |> render() =~ "Why did this pull wipe?"

    assert length(view |> render() |> Floki.parse_document!() |> Floki.find("[data-builtin]")) ==
             8

    assert has_element?(view, "#choose-free-text")
    view |> element("#builtin-low_performers") |> render_click()
    assert has_element?(view, "#builtin-selection", "damage_done")
    assert has_element?(view, "#question-model")
  end

  test "wipe cause answers through the real runner with zero model calls", %{conn: conn, log: log} do
    dim =
      Repo.insert!(%WeGoNext.Gold.DimEncounter{
        source_file_path: log.file_path,
        source_encounter_key: "picker-pull",
        name: "Sszorak",
        wow_encounter_id: "3176",
        start_byte: 0,
        start_time: ~U[2026-09-06 23:00:00.000000Z],
        difficulty_id: 15,
        fight_time_ms: 180_000,
        success: false
      })

    pull =
      Repo.insert!(%WeGoNext.Encounters.Encounter{
        combat_log_file_id: log.id,
        name: dim.name,
        wow_encounter_id: dim.wow_encounter_id,
        start_byte: 0,
        start_time: dim.start_time,
        fight_time_ms: dim.fight_time_ms,
        success: false
      })

    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&scope=pull:#{pull.id}")
    view |> element("#open-question-picker") |> render_click()
    view |> element("#builtin-wipe_cause") |> render_click()
    refute has_element?(view, "#question-model")
    view |> form("#ask-question") |> render_submit()
    [question] = Repo.all(Analysis.Question)
    Analysis.subscribe_question(question.id)

    unless Analysis.get_question(question.id).state == "answered" do
      assert_receive {:analysis_question, id, {:answer, _}}, 5000
      assert id == question.id
    end

    question = Analysis.get_question(question.id)
    assert question.lifecycle["kind"] == "builtin"
    assert question.lifecycle["model_calls"] == 0
    assert question.state == "answered"
    refute_received :unexpected_model_call

    assert has_element?(view, "#analysis-answer", "Death observations are stale")

    assert [%{tool: "wipe_cause"}] = Repo.all(Analysis.ToolCall)
    assert has_element?(view, "#analysis-progress", "Built-in · no model")
    assert has_element?(view, "#analysis-progress", "1 evidence check")
  end

  test "promoted wipe cause runs without a model choice or model request", %{conn: conn, log: log} do
    # No imported gold pulls: the deterministic path must explain why rather than
    # falling through to a paid model for missing warehouse data.
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}")
    view |> element("#open-question-picker") |> render_click()
    view |> element("#builtin-wipe_cause") |> render_click()
    refute has_element?(view, "#question-model")
    view |> form("#ask-question") |> render_submit()
    assert has_element?(view, "#question-error", "Select a pull")
    assert Repo.all(Analysis.Question) == []
  end
end
