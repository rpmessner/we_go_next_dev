defmodule WeGoNext.Analysis.CodexTest do
  use ExUnit.Case, async: false
  alias WeGoNext.Analysis.Codex

  setup do
    fixture = WeGoNext.CodexFixture.start()

    token =
      WeGoNext.Analysis.ToolLease.issue(self(), "offline-question", "offline-session", 60_000)

    %{fixture | opts: Keyword.put(fixture.opts, :tool_lease, token)}
  end

  test "real app-server streams, calls the local MCP stub, and records unknown cost", %{
    opts: opts,
    marker: marker
  } do
    owner = self()

    assert {:ok, response} =
             Codex.request(
               "Use only Analysis Tools.",
               [%{role: "user", content: "Call list_pulls once then answer."}],
               "offline-probe",
               &send(owner, &1),
               opts
             )

    refute File.exists?(marker), "Codex must not start inherited MCP servers"
    assert response["content"] == [%{"type" => "text", "text" => "Offline probe answer."}]
    assert response["usage"]["cost_usd"] == nil
    assert response["usage"]["cost_kind"] == "unknown"
    assert response["usage"]["total_tokens"] == 220
    assert_receive {:text_delta, "Offline probe answer."}
    assert_receive {:codex_tool, %{"tool" => "list_pulls"}}
  end

  test "reported token crossing stops without publishing an answer", %{opts: opts} do
    owner = self()

    assert {:error, "Codex question token budget exceeded"} =
             Codex.request(
               "Use only Analysis Tools.",
               [%{role: "user", content: "Call list_pulls once then answer."}],
               "offline-probe",
               &send(owner, &1),
               Keyword.put(opts, :token_budget, 1)
             )

    assert_receive :budget_exceeded
  end
end
