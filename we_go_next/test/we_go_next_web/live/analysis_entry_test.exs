defmodule WeGoNextWeb.AnalysisEntryTest do
  use WeGoNextWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias WeGoNext.{Accounts, CombatLogFile, Repo}

  setup do
    log =
      Repo.insert!(%CombatLogFile{
        user_id: Accounts.get_or_create_default_user().id,
        file_path: "/entry.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    %{log: log}
  end

  test "Tonight cards and encounter detail enter the picker at the exact pull", %{conn: conn} do
    f = WeGoNext.AnalysisEntryFixture.create()

    for {path, selector} <- [
          {"/tonight?log=#{f.log.id}", "#ask-why-0"},
          {"/encounters/#{f.dim.source_encounter_key}?tab=damage", "#ask-about-pull"}
        ] do
      {:ok, view, _} = live(conn, path)

      href =
        view
        |> element(selector)
        |> render()
        |> Floki.parse_fragment!()
        |> Floki.attribute("href")
        |> hd()

      {:ok, picker, _} = live(conn, href)
      assert has_element?(picker, "#question-picker")
      assert has_element?(picker, "#analysis-breadcrumb", "Pull 1")
      picker |> element("#cancel-question-picker") |> render_click()
      assert_redirect(picker, path)
    end
  end

  test "Failures asks for a log before opening the mechanic picker and retains filters", %{
    conn: conn
  } do
    f = WeGoNext.AnalysisEntryFixture.create()
    origin = "/failures?start_date=2026-09-01&end_date=2026-09-10"
    {:ok, view, _} = live(conn, origin)

    href =
      view
      |> element("a", "Ask about this mechanic")
      |> render()
      |> Floki.parse_fragment!()
      |> Floki.attribute("href")
      |> hd()

    {:ok, picker, _} = live(conn, href)
    assert has_element?(picker, "#analysis-no-log")
    assert has_element?(picker, "#entry-mechanic", "Eternal Venom")

    picker
    |> element("form[phx-change=select_log]")
    |> render_change(%{"log" => to_string(f.log.id)})

    assert has_element?(picker, "#question-picker")
    assert has_element?(picker, "#analysis-breadcrumb", "Mechanic · Eternal Venom")
    picker |> element("#cancel-question-picker") |> render_click()
    assert_redirect(picker, origin)
  end

  test "docked analysis shows only this pull's question and opens the same full answer", %{
    conn: conn
  } do
    f = WeGoNext.AnalysisEntryFixture.create()
    question = WeGoNext.AnalysisEntryFixture.question(f)
    path = "/encounters/#{f.dim.source_encounter_key}"
    {:ok, view, _} = live(conn, path <> "?tab=damage&analysis=#{question.id}")
    assert has_element?(view, "#analysis-dock", question.text)
    assert has_element?(view, "#dock-answer", "Check Eternal Venom positioning")

    assert has_element?(
             view,
             "#open-full-analysis[href='/analysis?log=#{f.log.id}&question=#{question.id}']"
           )

    view |> element("button[phx-value-tab=deaths]") |> render_click()
    assert has_element?(view, "#analysis-dock")
    view |> element("#close-analysis-dock") |> render_click()
    assert_patch(view, path <> "?tab=deaths")
    refute has_element?(view, "#analysis-dock")

    other = WeGoNext.AnalysisEntryFixture.create()
    foreign = WeGoNext.AnalysisEntryFixture.question(other)
    {:ok, view, _} = live(conn, path <> "?analysis=#{foreign.id}")
    assert has_element?(view, "#analysis-dock", "Choose a saved question")
    refute has_element?(view, "#dock-answer")
  end

  test "a built-in submitted from encounter detail returns to the dock without a model", %{
    conn: conn
  } do
    f = WeGoNext.AnalysisEntryFixture.create()
    Req.Test.set_req_test_to_shared()

    Req.Test.stub(__MODULE__, fn _ ->
      flunk("Entry points must not make a model request for a built-in")
    end)

    Application.put_env(:we_go_next, :analysis_question_options,
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    on_exit(fn -> Application.delete_env(:we_go_next, :analysis_question_options) end)
    origin = "/encounters/#{f.dim.source_encounter_key}?tab=deaths"
    params = %{log: f.log.id, scope: "pull:#{f.pull.id}", picker: "1", return_to: origin}
    {:ok, picker, _} = live(conn, "/analysis?" <> URI.encode_query(params))
    picker |> element("#builtin-wipe_cause") |> render_click()
    picker |> form("#ask-question") |> render_submit()
    [q] = Repo.all(WeGoNext.Analysis.Question)

    assert_redirect(
      picker,
      "/encounters/#{f.dim.source_encounter_key}?analysis=#{q.id}&tab=deaths"
    )

    {:ok, dock, _} = live(conn, origin <> "&analysis=#{q.id}")
    assert has_element?(dock, "#analysis-dock", q.text)
    assert q.lifecycle["kind"] == "builtin"
    WeGoNext.Analysis.subscribe_question(q.id)

    unless WeGoNext.Analysis.get_question(q.id).state == "answered" do
      assert_receive {:analysis_question, id, {:answer, _}}, 5000
      assert id == q.id
    end
  end

  test "dock streams only its selected running question and restores stopped state", %{conn: conn} do
    f = WeGoNext.AnalysisEntryFixture.create()
    q = WeGoNext.AnalysisEntryFixture.question(f, "writing")
    path = "/encounters/#{f.dim.source_encounter_key}?analysis=#{q.id}"
    {:ok, view, _} = live(conn, path)
    send(view.pid, {:analysis_question, Ecto.UUID.generate(), {:text_delta, "Wrong answer"}})
    refute has_element?(view, "#dock-answer")
    send(view.pid, {:analysis_question, q.id, {:text_delta, "Partial answer"}})
    assert has_element?(view, "#dock-answer", "Partial answer")

    q
    |> Ecto.Changeset.change(state: "failed", error: "Offline model unavailable")
    |> Repo.update!()

    send(view.pid, {:analysis_question, q.id, :changed})
    assert has_element?(view, "#dock-status", "Analysis failed")
    send(view.pid, {:analysis_question, q.id, {:text_delta, "Late text"}})
    refute has_element?(view, "#dock-answer", "Late text")
    {:ok, reloaded, _} = live(conn, path)
    assert has_element?(reloaded, "#analysis-dock [role=alert]", "Offline model unavailable")
  end

  test "a repeated mechanic entry never selects another saved mechanic", %{conn: conn, log: log} do
    {:ok, session} = WeGoNext.Analysis.start_session(%{"log" => to_string(log.id)})

    for mechanic <- ["Eternal Venom", "Other mechanic"] do
      Repo.insert!(%WeGoNext.Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id, "mechanic" => mechanic, "boss" => "Twin Fangs"},
        text: mechanic,
        state: "answered",
        answer: "Saved answer",
        model: session.model
      })
    end

    params = %{
      log: log.id,
      picker: "1",
      mechanic: "Eternal Venom",
      boss: "Twin Fangs",
      return_to: "/failures"
    }

    {:ok, view, _} = live(conn, "/analysis?" <> URI.encode_query(params))
    assert has_element?(view, "#analysis-breadcrumb", "Mechanic · Eternal Venom")
    refute has_element?(view, "#analysis-breadcrumb", "Other mechanic")
  end

  test "external picker opens immediately and Cancel returns to its exact origin", %{
    conn: conn,
    log: log
  } do
    origin = "/tonight?log=#{log.id}"

    {:ok, view, _} =
      live(conn, "/analysis?" <> URI.encode_query(%{log: log.id, picker: "1", return_to: origin}))

    assert has_element?(view, "#question-picker")
    view |> element("#cancel-question-picker") |> render_click()
    assert_redirect(view, origin)
  end
end
