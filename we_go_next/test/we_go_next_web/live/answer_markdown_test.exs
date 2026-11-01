defmodule WeGoNextWeb.AnswerMarkdownTest do
  use ExUnit.Case, async: true
  import Phoenix.LiveViewTest, only: [render_component: 2]
  alias WeGoNextWeb.AnalysisLive.AnswerMarkdown

  @evidence [%{tool: "deaths"}]

  test "every streaming prefix is safe, then complete syntax renders structure" do
    text =
      "## Result\n\n3. **[Sszorak pull 5, deaths]**\n   - *Move* and `cooldown`\n\n<script>alert(1)</script>\n\n**open"

    for count <- 0..String.length(text) do
      html = render(String.slice(text, 0, count))
      assert length(Floki.find(html, "#analysis-answer")) == 1
      assert Floki.find(html, "script, img, iframe, a, [onclick], [style]") == []

      for {"button", attrs, _} <- Floki.find(html, "button") do
        assert {"phx-click", "inspect_evidence"} in attrs
        assert {"phx-value-citation", "[Sszorak pull 5, deaths]"} in attrs
      end
    end

    html = render(text)
    assert [_] = Floki.find(html, "ol[start='3'] > li strong button")
    assert [_] = Floki.find(html, "ol ul li em")
    assert Floki.text(html) =~ "**open"
  end

  test "unfinished markers remain text rather than incomplete DOM" do
    for text <- ["**not yet", "*not yet", "1. ", "- ", "`not yet", "[Sszorak pull 5, dea"] do
      html = render(text)
      assert String.trim(Floki.text(html)) == String.trim(text)
      assert Floki.find(html, "strong, em, code, ol, ul, button") == []
    end
  end

  test "citations work in every supported text container without enabling unknown evidence" do
    for wrap <- [
          &("# " <> &1),
          &("**" <> &1 <> "**"),
          &("*" <> &1 <> "*"),
          &("- " <> &1),
          &("`" <> &1 <> "`"),
          &("1. " <> &1)
        ] do
      html = render(wrap.("[Sszorak pull 5, deaths] [unknown]"))
      assert [_] = Floki.find(html, "button")
      assert Floki.text(html) =~ "[unknown]"
    end
  end

  test "unfinished code blocks preserve literal list markers" do
    for text <- ["```\n- ", "    - ", "```\n1. "] do
      html = render(text)
      assert [_] = Floki.find(html, "pre code")
      refute Floki.find(html, "code") |> Floki.text() |> String.contains?("\\")
    end
  end

  test "entities are text, code is literal, and model attributes are discarded" do
    html =
      render(
        "&lt;script&gt; &amp; &#65;\n\n`&lt;script&gt;`\n\n**bold**{: onclick=\"evil()\" class=\"fixed\"}\n\n<strong>raw HTML</strong>"
      )

    assert Floki.text(html) =~ "<script> & A"
    assert Floki.find(html, "script, [onclick], .fixed") == []
    assert Floki.find(html, "code") |> Floki.text() == "&lt;script&gt;"
    assert length(Floki.find(html, "strong")) == 1
    assert Floki.text(html) =~ "raw HTML"
  end

  defp render(text) do
    render_component(&AnswerMarkdown.answer/1, text: text, evidence: @evidence)
    |> Floki.parse_fragment!()
  end
end
