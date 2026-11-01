defmodule WeGoNext.Integration.Pages.TonightPage do
  @moduledoc "Tonight page actions, visual evidence, and layout assertions."
  use Wallaby.DSL
  import ExUnit.Assertions

  def navigate(session, log_id \\ nil) do
    path = if log_id, do: "/tonight?log=#{log_id}", else: "/tonight"
    session |> visit(path) |> assert_has(Query.css("h1", text: "Tonight"))
  end

  def assert_text(session, text), do: assert_has(session, Query.css("#tonight", text: text))

  def assert_phase(session, phase) do
    session
    |> assert_has(Query.css("article[data-phase='#{phase}']", minimum: 1))
    |> execute_script(
      "document.querySelector(\"article[data-phase='#{phase}']\").scrollIntoView({block: 'center'})"
    )
  end

  def repeating(session) do
    session
    |> assert_has(Query.css("#tonight-repeating h3", text: "Sszorak"))
    |> assert_has(Query.css("#tonight-repeating h3", text: "The Twin Fangs"))
    |> execute_script(
      "document.querySelector('#tonight-repeating').scrollIntoView({block: 'start'})"
    )
  end

  def expand_first_repeats(session) do
    session
    |> click(Query.css("#tonight-repeating > div:first-of-type button"))
    |> assert_first_expanded()
  end

  def assert_first_expanded(session) do
    session
    |> assert_has(Query.css("#tonight-repeating > div:first-of-type button[aria-expanded=true]"))
    |> assert_has(Query.css("#tonight-repeating > div:first-of-type ul[id] li", minimum: 1))
  end

  def collapse_first_repeats(session),
    do: click(session, Query.css("#tonight-repeating > div:first-of-type button"))

  def health_card(session, text) do
    session
    |> assert_has(Query.css("article[data-phase='ready']", text: text, minimum: 1))
    |> execute_script(
      "Array.from(document.querySelectorAll('article[data-phase=ready]')).find(c => c.textContent.includes(#{Jason.encode!(text)})).scrollIntoView({block: 'center'})"
    )
  end

  def refute_phase(session, phase),
    do: refute_has(session, Query.css("article[data-phase='#{phase}']"))

  def assert_cards(session, count),
    do: assert_has(session, Query.css("#tonight article", count: count))

  def screenshot(session, name) do
    session |> assert_no_overflow() |> take_screenshot(name: "tonight-#{name}", log: true)
  end

  def desktop(session), do: resize_window(session, 1280, 1100)
  def mobile(session), do: resize_window(session, 390, 1000)

  def assert_no_overflow(session) do
    execute_script(
      session,
      "return document.documentElement.scrollWidth <= window.innerWidth",
      fn result ->
        assert result, "Tonight must not overflow horizontally"
      end
    )

    session
  end
end
