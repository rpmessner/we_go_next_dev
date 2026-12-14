defmodule WeGoNext.Integration.Pages.AnalysisEntryPage do
  @moduledoc "Entry/picker/dock actions and responsive evidence."
  use Wallaby.DSL
  import Wallaby.Query
  import ExUnit.Assertions
  alias WeGoNext.Integration.Pages.AnalysisPage

  def navigate(session, path), do: visit(session, path)
  def ask_why(session), do: click(session, css("#ask-why-0"))
  def ask_pull(session), do: click(session, css("#ask-about-pull"))
  def ask_mechanic(session), do: click(session, link("Ask about this mechanic"))
  def cancel(session), do: click(session, css("#cancel-question-picker"))
  def cancel_log(session), do: click(session, css("#cancel-entry"))
  def open_dock(session), do: click(session, css("#show-analysis-dock"))
  def close_dock(session), do: click(session, css("#close-analysis-dock"))
  def full_analysis(session), do: click(session, css("#open-full-analysis"))
  def select_log(session, log), do: click(session, css("#analysis-log option[value='#{log.id}']"))

  def assert_picker(session, scope),
    do:
      session
      |> assert_has(css("#question-picker"))
      |> assert_has(css("#analysis-breadcrumb", text: scope))

  def assert_tonight(session),
    do: assert_has(session, css("#tonight nav[aria-label='Main navigation']"))

  def assert_encounter(session), do: assert_has(session, css("#ask-about-pull"))
  def assert_no_log(session), do: assert_has(session, css("#analysis-no-log"))

  def assert_mechanic(session),
    do: assert_has(session, css("#entry-mechanic", text: "Eternal Venom"))

  def assert_dock(session, state),
    do: assert_has(session, css("#analysis-dock[data-state='#{state}']"))

  def assert_preview(session, text), do: assert_has(session, css("#dock-answer", text: text))
  def assert_full(session, text), do: assert_has(session, css("#selected-question", text: text))
  def assert_closed(session), do: assert_has(session, css("#analysis-dock", count: 0))

  def both_sizes(session, name, focus \\ nil) do
    for {size, resize} <- [{"desktop", &AnalysisPage.desktop/1}, {"390", &AnalysisPage.mobile/1}] do
      session
      |> resize.()
      |> focus_state(focus)
      |> AnalysisPage.assert_no_overflow()
      |> assert_picker_in_view()
      |> take_screenshot(name: "#{name}_#{size}")
    end

    AnalysisPage.desktop(session)
  end

  defp focus_state(session, :pull_card) do
    execute_script(
      session,
      "document.querySelector('#pull-0').scrollIntoView({block: 'center'});"
    )
  end

  defp focus_state(session, :mechanic) do
    session =
      execute_script(
        session,
        "return [...document.querySelectorAll('a')].find(a => a.textContent.includes('Ask about this mechanic')).getBoundingClientRect().height <= 24;",
        fn fits -> assert fits end
      )

    execute_script(
      session,
      "[...document.querySelectorAll('a')].find(a => a.textContent.includes('Ask about this mechanic')).scrollIntoView({block: 'center'});"
    )
  end

  defp focus_state(session, _) do
    execute_script_async(
      session,
      "const done = arguments[arguments.length - 1]; requestAnimationFrame(() => requestAnimationFrame(() => { window.scrollTo(0, 0); requestAnimationFrame(() => done(window.scrollY)); }));",
      fn y -> assert y == 0 end
    )
  end

  defp assert_picker_in_view(session) do
    execute_script(
      session,
      "const picker = document.querySelector('#question-picker'); return !picker || picker.getBoundingClientRect().top < 600;",
      fn visible -> assert visible end
    )
  end

  def assert_location(session, path, params) do
    session =
      case path do
        "/failures" -> assert_has(session, css("h1", text: "Mechanic Failures"))
        "/tonight" -> assert_tonight(session)
        "/analysis" -> assert_has(session, css("h1", text: "Analysis"))
        _ -> assert_encounter(session)
      end

    execute_script(
      session,
      "return {path: location.pathname, query: Object.fromEntries(new URLSearchParams(location.search))};",
      fn location ->
        assert location["path"] == path
        assert location["query"] == params
      end
    )
  end
end
