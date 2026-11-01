defmodule WeGoNext.Integration.Pages.AnalysisPage do
  @moduledoc "Analysis page actions and assertions for the browser flow."
  use Wallaby.DSL
  import Wallaby.Query
  import ExUnit.Assertions

  def navigate(session, params \\ %{}),
    do: visit(session, "/analysis?" <> URI.encode_query(params))

  def ensure_page_loaded(session), do: assert_has(session, css("h1", text: "Analysis"))

  def assert_no_log(session),
    do: assert_has(session, css("#analysis-no-log", text: "Choose an imported log"))

  def assert_empty(session), do: assert_has(session, css("#analysis-empty"))

  def ask(session, text) do
    session
    |> fill_in(css("#question-text"), with: text)
    |> click(css("#question-model option[value='claude-opus-5-5']"))
    |> click(button("Ask"))
  end

  def assert_running(session),
    do: assert_has(session, css("#analysis-progress", text: "Examining the log"))

  def assert_answer(session, text), do: assert_has(session, css("#analysis-answer", text: text))

  def assert_stopped(session),
    do: assert_has(session, css("#analysis-progress", text: "Analysis failed"))

  def assert_no_overflow(session) do
    execute_script(
      session,
      "return document.documentElement.scrollWidth <= window.innerWidth;",
      fn fits -> assert fits end
    )
  end

  def focus_answer(session),
    do:
      execute_script(
        session,
        "document.getElementById('selected-question').scrollIntoView({block: 'start'});"
      )

  def tab(session, tab), do: click(session, css("#tab-#{tab}"))
  def inspect_first(session), do: click(session, css("#evidence-0"))
  def close_inspector(session), do: click(session, css("#close-inspector"))
  def raw_calls(session), do: click(session, css("#analysis-checked summary"))

  def record_wrong(session) do
    session
    |> fill_in(css("#verdict-correction"),
      with: "Feign Death, not a real death. Verify survival evidence."
    )
    |> click(button("Wrong", exact: true))
    |> assert_has(css("#analysis-verdict", text: "Verdict recorded"))
  end

  def focus_inspector(session),
    do:
      execute_script(
        session,
        "document.getElementById('evidence-inspector').scrollIntoView({block: 'start'});"
      )

  def review_shots(session) do
    for {size, resize} <- [{"desktop", &desktop/1}, {"390", &mobile/1}] do
      browser = resize.(session) |> focus_answer()

      for tab <- ~w(answer evidence checked verdict) do
        browser = browser |> tab(tab) |> assert_no_overflow()
        screenshot(browser, "review_#{size}_#{tab}")

        if tab == "evidence" do
          browser
          |> inspect_first()
          |> focus_inspector()
          |> assert_no_overflow()
          |> screenshot("review_#{size}_inspector")
          |> click(css("#evidence-inspector a"))
          |> assert_has(css("#back-to-answer"))
          |> assert_has(css("#death-Player-Kahnu-10000"))
          |> assert_no_overflow()
          |> screenshot("review_#{size}_recap")
          |> click(css("#back-to-answer a"))
          |> assert_has(css("#analysis-answer"))
          |> focus_answer()
        end

        if tab == "checked" do
          browser |> raw_calls() |> assert_no_overflow() |> screenshot("review_#{size}_raw_calls")
        end
      end
    end

    session |> desktop() |> tab("verdict") |> record_wrong() |> screenshot("review_verdict_saved")
  end

  def open_picker(session), do: click(session, css("#open-question-picker"))
  def choose_builtin(session, id), do: click(session, css("#builtin-#{id}"))
  def cancel_picker(session), do: click(session, css("#cancel-question-picker"))

  def focus_picker(session),
    do:
      execute_script(
        session,
        "document.getElementById('question-picker').scrollIntoView({block: 'start'});"
      )

  def focus_composer(session),
    do:
      execute_script(
        session,
        "document.getElementById('ask-question').scrollIntoView({block: 'start'});"
      )

  def picker_shots(session) do
    for {size, resize} <- [{"desktop", &desktop/1}, {"390", &mobile/1}] do
      resize.(session)
      |> open_picker()
      |> focus_picker()
      |> assert_no_overflow()
      |> screenshot("picker_#{size}_open")
      |> choose_builtin("low_performers")
      |> focus_composer()
      |> assert_no_overflow()
      |> screenshot("picker_#{size}_guided")
      |> open_picker()
      |> choose_builtin("wipe_cause")
      |> focus_composer()
      |> assert_no_overflow()
      |> screenshot("picker_#{size}_instant")
    end

    session
    |> click(button("Run", exact: true))
    |> assert_has(css("#analysis-answer", text: "Deterministic Tool result"))
    |> focus_answer()
    |> screenshot("picker_390_answer")
    |> desktop()
    |> focus_answer()
    |> assert_no_overflow()
    |> screenshot("picker_desktop_answer")
  end

  def screenshot(session, name), do: take_screenshot(session, name: "analysis_#{name}")
  def desktop(session), do: resize_window(session, 1440, 1100)
  def mobile(session), do: resize_window(session, 390, 844)
end
