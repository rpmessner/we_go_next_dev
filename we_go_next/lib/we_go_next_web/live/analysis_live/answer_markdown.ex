defmodule WeGoNextWeb.AnalysisLive.AnswerMarkdown do
  @moduledoc "Safe Markdown structure; only HEEx creates markup and recorded evidence buttons."
  use WeGoNextWeb, :html
  import Kernel, except: [node: 1]

  alias WeGoNext.Analysis.AnswerReview

  @tags ~w(p h1 h2 h3 h4 h5 h6 strong em ul ol li code pre blockquote hr br del)

  attr(:text, :string, required: true)
  attr(:evidence, :list, required: true)

  def answer(assigns) do
    assigns = assign(assigns, :nodes, parse(assigns.text))

    ~H"""
    <article id="analysis-answer" role="tabpanel" aria-label="Answer" class="analysis-markdown mt-6 min-w-0 break-words text-sm leading-7 text-zinc-200">
      <.nodes nodes={@nodes} evidence={@evidence} />
    </article>
    """
  end

  defp parse(text) do
    # Warnings (including unfinished streaming input) still carry a usable AST.
    {_status, ast, _messages} = EarmarkParser.as_ast(text)
    pending = escape_pending_list(text)

    if pending == text or ends_in_code?(ast) do
      ast
    else
      {_status, ast, _messages} = EarmarkParser.as_ast(pending)
      ast
    end
  end

  defp ends_in_code?(nodes) do
    case List.last(nodes) do
      {"pre", _, _, _} -> true
      {_, _, children, _} -> ends_in_code?(children)
      _ -> false
    end
  end

  defp escape_pending_list(text) do
    # An empty final list marker is still arriving, not an empty bullet to hide.
    Regex.replace(~r/(^|\n)([ \t]*)([-+*]|\d+[.)])([ \t]*)\z/, text, &escape_list_match/5)
  end

  defp escape_list_match(_, line, indent, marker, space) do
    escaped = Regex.replace(~r/[-+*.)]/, marker, fn char -> "\\" <> char end)
    line <> indent <> escaped <> space
  end

  defp nodes(assigns) do
    ~H"""
    <.node :for={node <- @nodes} node={node} evidence={@evidence} literal={assigns[:literal] || false} />
    """
  end

  defp node(%{node: text} = assigns) when is_binary(text) do
    text = if assigns.literal, do: text, else: decode_entities(text)
    assigns = assign(assigns, :parts, AnswerReview.parts(text))

    ~H"""
    <%= for part <- @parts do %><button :if={cited?(part, @evidence)} type="button" phx-click="inspect_evidence" phx-value-citation={part} class="text-left text-blue-400 underline decoration-blue-400/40 underline-offset-4 hover:text-blue-300 focus-visible:outline focus-visible:outline-2 focus-visible:outline-blue-400">{part}</button><%= if !cited?(part, @evidence), do: part %><% end %>
    """
  end

  defp node(%{node: {tag, attrs, children, meta}} = assigns) do
    assigns =
      assign(assigns,
        tag: tag,
        children: children,
        allowed: tag in @tags and not Map.get(meta, :verbatim, false),
        start: list_start(tag, attrs),
        literal: assigns.literal or tag in ~w(code pre)
      )

    ~H"""
    <.dynamic_tag :if={@allowed} tag_name={@tag} {%{start: @start}}><.nodes nodes={@children} evidence={@evidence} literal={@literal} /></.dynamic_tag><.nodes :if={!@allowed} nodes={@children} evidence={@evidence} literal={@literal} />
    """
  end

  defp cited?(part, evidence),
    do: AnswerReview.citation?(part) and AnswerReview.citation_index(part, evidence) != nil

  defp list_start("ol", attrs) do
    case List.keyfind(attrs, "start", 0) do
      {"start", value} -> if Regex.match?(~r/\A[0-9]{1,9}\z/, value), do: value
      _ -> nil
    end
  end

  defp list_start(_, _), do: nil

  defp decode_entities(text) do
    # Escape tag openers before using the existing HTML tokenizer for entities only.
    text |> String.replace("<", "&lt;") |> Floki.parse_fragment!() |> Floki.text(sep: "")
  end
end
