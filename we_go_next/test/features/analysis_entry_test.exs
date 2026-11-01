defmodule WeGoNextWeb.AnalysisEntryFeatureTest do
  use WeGoNextWeb.FeatureCase, async: false
  alias WeGoNext.AnalysisEntryFixture, as: Fixture
  alias WeGoNext.Integration.Pages.AnalysisEntryPage, as: Entry

  setup do
    old = Application.get_env(:wallaby, :screenshot_dir)
    Application.put_env(:wallaby, :screenshot_dir, "/tmp/briefs/wgn-entry-shots")
    Req.Test.set_req_test_to_shared()
    Req.Test.stub(__MODULE__, fn _ -> flunk("No model calls allowed in entry navigation") end)

    Application.put_env(:we_go_next, :analysis_question_options,
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    on_exit(fn ->
      Application.put_env(:wallaby, :screenshot_dir, old)
      Application.delete_env(:we_go_next, :analysis_question_options)
    end)

    %{fixture: Fixture.create()}
  end

  test "the three scoped entry points return to their source at both widths", %{
    session: browser,
    fixture: f
  } do
    browser =
      browser
      |> Entry.navigate("/tonight?log=#{f.log.id}")
      |> Entry.assert_tonight()
      |> Entry.both_sizes("01_tonight")
      |> Entry.both_sizes("01b_tonight_card", :pull_card)

    browser =
      browser
      |> Entry.ask_why()
      |> Entry.assert_picker("Pull 1")
      |> Entry.both_sizes("02_tonight_picker")
      |> Entry.cancel()
      |> Entry.assert_tonight()

    Entry.assert_location(browser, "/tonight", %{"log" => to_string(f.log.id)})
    path = "/encounters/#{f.dim.source_encounter_key}"

    browser =
      browser
      |> Entry.navigate(path <> "?tab=damage")
      |> Entry.assert_encounter()
      |> Entry.both_sizes("03_encounter")

    browser =
      browser
      |> Entry.ask_pull()
      |> Entry.assert_picker("Pull 1")
      |> Entry.both_sizes("04_encounter_picker")
      |> Entry.cancel()
      |> Entry.assert_encounter()

    Entry.assert_location(browser, path, %{"tab" => "damage"})

    browser =
      browser
      |> Entry.navigate("/failures?start_date=2026-09-01&end_date=2026-09-10")
      |> Entry.both_sizes("05_failures", :mechanic)
      |> Entry.ask_mechanic()
      |> Entry.assert_no_log()
      |> Entry.assert_mechanic()
      |> Entry.both_sizes("06_mechanic_choose_log")

    browser =
      browser
      |> Entry.select_log(f.log)
      |> Entry.assert_picker("Mechanic · Eternal Venom")
      |> Entry.both_sizes("07_mechanic_picker")
      |> Entry.cancel()

    Entry.assert_location(browser, "/failures", %{
      "start_date" => "2026-09-01",
      "end_date" => "2026-09-10"
    })

    browser
    |> Entry.ask_mechanic()
    |> Entry.assert_no_log()
    |> Entry.cancel_log()
    |> Entry.assert_location("/failures", %{
      "start_date" => "2026-09-01",
      "end_date" => "2026-09-10"
    })
  end

  test "empty, running, streaming and terminal dock states link to the same question", %{
    session: browser,
    fixture: f
  } do
    path = "/encounters/#{f.dim.source_encounter_key}"

    browser =
      browser
      |> Entry.navigate(path)
      |> Entry.open_dock()
      |> Entry.assert_dock(:empty)
      |> Entry.both_sizes("08_dock_empty")

    browser |> Entry.close_dock() |> Entry.assert_closed()
    q = Fixture.question(f, "writing")

    browser =
      browser
      |> Entry.navigate(path <> "?analysis=#{q.id}")
      |> Entry.assert_dock(:running)
      |> Entry.both_sizes("09_dock_running")

    Phoenix.PubSub.broadcast(
      WeGoNext.PubSub,
      WeGoNext.Analysis.QuestionRunner.topic(q.id),
      {:analysis_question, q.id,
       {:text_delta,
        "Kahnu took Eternal Venom damage. Check positioning before the next pull [inference]."}}
    )

    browser =
      browser
      |> Entry.assert_preview("Kahnu took Eternal Venom")
      |> Entry.both_sizes("10_dock_streaming")

    q =
      q
      |> Ecto.Changeset.change(
        state: "answered",
        answer: "Check Eternal Venom positioning before the next pull [inference]."
      )
      |> Repo.update!()

    Phoenix.PubSub.broadcast(
      WeGoNext.PubSub,
      WeGoNext.Analysis.QuestionRunner.topic(q.id),
      {:analysis_question, q.id, :changed}
    )

    browser =
      browser
      |> Entry.assert_dock(:answered)
      |> Entry.assert_preview("Check Eternal Venom positioning")
      |> Entry.both_sizes("11_dock_answered")
      |> Entry.full_analysis()
      |> Entry.assert_full(q.text)

    Entry.assert_location(browser, "/analysis", %{
      "log" => to_string(f.log.id),
      "question" => q.id
    })

    q
    |> Ecto.Changeset.change(state: "failed", error: "Offline model unavailable", answer: nil)
    |> Repo.update!()

    browser
    |> Entry.navigate(path <> "?analysis=#{q.id}")
    |> Entry.assert_dock(:stopped)
    |> Entry.both_sizes("12_dock_stopped")
  end
end
