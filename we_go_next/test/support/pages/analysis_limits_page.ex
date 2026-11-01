defmodule WeGoNext.Integration.Pages.AnalysisLimitsPage do
  @moduledoc false
  use Wallaby.DSL
  import Wallaby.Query
  alias WeGoNext.Integration.Pages.AnalysisPage

  def cancel(session), do: click(session, css("#cancel-question"))
  def retry(session), do: click(session, css("#retry-question"))
  def continue(session), do: click(session, css("#continue-question"))
  def assert_text(session, text), do: assert_has(session, css("#selected-question", text: text))
  def assert_waiting(session), do: assert_has(session, css("#continue-question[disabled]"))
  def assert_no_error(session), do: refute_has(session, css("#selected-question [role='alert']"))
  def shots(session, name), do: AnalysisPage.both_sizes(session, "limits_#{name}")
end
