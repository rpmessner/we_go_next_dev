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
    |> click(css("#ask-question button[type='submit']"))
  end

  def assert_running(session),
    do: assert_has(session, css("#analysis-progress", text: "Examining the log"))

  def assert_writing(session),
    do: assert_has(session, css("#analysis-progress", text: "Writing the answer"))

  def assert_answer(session, text) do
    # Markdown paragraphs have semantic spacing rather than literal blank-line text.
    text
    |> String.split("\n\n", trim: true)
    |> Enum.reduce(session, fn paragraph, browser ->
      assert_has(browser, css("#analysis-answer", text: paragraph))
    end)
  end

  def assert_markdown_answer(session) do
    session
    |> assert_has(css("#analysis-answer > p strong", text: "Kahnu"))
    |> assert_has(css("#analysis-answer ol > li strong", text: "2:35, Kahnu dies."))
    |> assert_has(css("#analysis-answer ol ul li", text: "three Viscous Cyst ticks"))
    |> assert_has(css("#analysis-answer li button", text: "2:26–2:35, deaths"))
  end

  def markdown_streaming_tail_shots(session) do
    for {size, resize} <- [{"desktop", &desktop/1}, {"390", &mobile/1}] do
      resize.(session)
      |> execute_script(
        "document.querySelector('#analysis-answer > ol > li:last-child').scrollIntoView({block: 'end'});"
      )
      |> assert_no_overflow()
      |> screenshot("markdown_streaming_tail_#{size}")
    end

    session
  end

  def markdown_detail_shots(session) do
    for {size, resize} <- [{"desktop", &desktop/1}, {"390", &mobile/1}] do
      browser = resize.(session)

      execute_script(
        browser,
        "document.querySelector('#analysis-answer ol ul').scrollIntoView({block: 'start'});"
      )
      |> assert_no_overflow()
      |> screenshot("markdown_nested_#{size}")

      execute_script(
        browser,
        "document.querySelector('#analysis-answer > p:last-child').scrollIntoView({block: 'end'});"
      )
      |> assert_no_overflow()
      |> screenshot("markdown_end_#{size}")
    end

    session
  end

  def inspect_markdown_citation(session),
    do: click(session, css("#analysis-answer li button", text: "2:26–2:35, deaths"))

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

  def assert_readable_tool_text(session) do
    execute_script(
      session,
      "const values = [...document.querySelectorAll('#analysis-answer dd span')]; return values.length > 0 && values.every(e => getComputedStyle(e).wordBreak !== 'break-all');",
      fn readable -> assert readable end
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
  def inspect_citation(session), do: click(session, css("#analysis-answer button"))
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

        if tab == "answer" do
          browser
          |> inspect_citation()
          |> focus_inspector()
          |> assert_no_overflow()
          |> screenshot("review_#{size}_citation")
          |> click(css("#evidence-inspector a"))
          |> assert_has(css("#back-to-answer"))
          |> screenshot("review_#{size}_citation_recap")
          |> click(css("#back-to-answer a"))
          |> assert_has(css("#analysis-answer"))
          |> focus_answer()
        end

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

    session |> desktop() |> tab("verdict") |> record_wrong() |> both_sizes("review_verdict_saved")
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
    |> assert_readable_tool_text()
    |> focus_answer()
    |> screenshot("picker_390_answer")
    |> desktop()
    |> focus_answer()
    |> assert_no_overflow()
    |> screenshot("picker_desktop_answer")
  end

  def focus_breadcrumb(session),
    do:
      execute_script(
        session,
        "document.getElementById('analysis-breadcrumb').scrollIntoView({block: 'start'});"
      )

  def focus_selected_tree(session),
    do:
      execute_script(
        session,
        "document.querySelector('#question-tree a[aria-current=true]').scrollIntoView({block: 'center'});"
      )

  def follow_up(session), do: click(session, css("#ask-follow-up"))
  def choose_free_text(session), do: click(session, css("#choose-free-text"))
  def reload(session), do: visit(session, Wallaby.Browser.current_url(session))

  def follow_up_shots(session, question) do
    for {size, resize} <- [{"desktop", &desktop/1}, {"390", &mobile/1}] do
      resize.(session)
      |> tab("checked")
      |> follow_up()
      |> focus_picker()
      |> assert_no_overflow()
      |> screenshot("follow_up_#{size}_picker")
      |> cancel_picker()
      |> assert_has(css("#follow-up-context", count: 0))
      |> assert_has(css("#analysis-checked"))
      |> focus_answer()
      |> screenshot("follow_up_#{size}_cancelled")
    end

    session |> follow_up() |> choose_free_text() |> assert_has(css("#follow-up-context"))

    for {size, resize} <- [{"desktop", &desktop/1}, {"390", &mobile/1}] do
      resize.(session)
      |> focus_composer()
      |> assert_no_overflow()
      |> screenshot("follow_up_#{size}_composer")
    end

    session
    |> ask(question)
    |> assert_answer("Inference: check defensive use")
    |> assert_has(css("#question-tree [data-question-depth='1']"))
    |> assert_has(css("#analysis-breadcrumb", text: question))

    for {size, resize} <- [{"desktop", &desktop/1}, {"390", &mobile/1}] do
      resize.(session)
      |> reload()
      |> assert_answer("Inference: check defensive use")
      |> focus_answer()
      |> assert_no_overflow()
      |> screenshot("follow_up_#{size}_child")
    end

    session
    |> click(css("#analysis-breadcrumb a[title='Why did this pull wipe?']"))
    |> assert_answer("Deterministic Tool result")
    |> focus_answer()
    |> screenshot("follow_up_390_parent_navigation")
    |> click(css("#question-tree [data-question-depth='1']"))
    |> assert_answer("Inference: check defensive use")
    |> follow_up()
    |> choose_builtin("wipe_cause")
    |> click(button("Run", exact: true))
    |> assert_answer("Deterministic Tool result")
    |> assert_has(css("#question-tree [data-question-depth='2']"))

    for {size, resize} <- [{"desktop", &desktop/1}, {"390", &mobile/1}] do
      resize.(session)
      |> reload()
      |> assert_has(css("#question-tree [data-question-depth='2']"))
      |> focus_answer()
      |> assert_no_overflow()
      |> screenshot("follow_up_#{size}_grandchild")
      |> focus_breadcrumb()
      |> screenshot("follow_up_#{size}_breadcrumb")
      |> focus_selected_tree()
      |> screenshot("follow_up_#{size}_tree")
    end

    session
  end

  def focus_primary(session),
    do:
      execute_script(
        session,
        "const panel = document.getElementById('selected-question') || document.getElementById('analysis-empty') || document.getElementById('analysis-no-log'); if (panel) panel.scrollIntoView({block: 'start'});"
      )

  def both_sizes(session, name) do
    session
    |> desktop()
    |> focus_primary()
    |> assert_no_overflow()
    |> screenshot("#{name}_desktop")
    |> mobile()
    |> focus_primary()
    |> assert_no_overflow()
    |> screenshot("#{name}_390")
    |> desktop()
  end

  def screenshot(session, name), do: take_screenshot(session, name: "analysis_#{name}")
  def desktop(session), do: resize_window(session, 1440, 1100)
  def mobile(session), do: resize_window(session, 390, 844)
end
