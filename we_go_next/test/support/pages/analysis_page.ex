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

  def ask(session, text, model \\ "claude-opus-5-5") do
    session
    |> fill_in(css("#question-text"), with: text)
    |> click(css("#question-model option[value='#{model}']"))
    |> click(button("Ask"))
  end

  def assert_running(session),
    do: assert_has(session, css("#analysis-progress", text: "Examining the log"))

  def assert_answer(session, text), do: assert_has(session, css("#analysis-answer", text: text))

  def assert_unknown_cost(session),
    do:
      assert_has(
        session,
        css("#analysis-progress", text: "Cost unknown · 220 / 1000 question tokens")
      )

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

  def screenshot(session, name), do: take_screenshot(session, name: "analysis_#{name}")
  def desktop(session), do: resize_window(session, 1440, 1100)
  def mobile(session), do: resize_window(session, 390, 844)
end
