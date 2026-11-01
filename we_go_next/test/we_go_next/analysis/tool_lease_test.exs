defmodule WeGoNext.Analysis.ToolLeaseTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Analysis.{MCP, ToolLease}

  defp call(session) do
    %{
      "jsonrpc" => "2.0",
      "id" => 1,
      "method" => "tools/call",
      "params" => %{"name" => "list_pulls", "arguments" => %{"session_id" => session}}
    }
  end

  test "capability is question-bound, expires, and cancellation closes every method" do
    token = ToolLease.issue(self(), "question", "own-session", 60_000)
    assert {:ok, _} = ToolLease.authorize(token, call("own-session"))
    assert {:error, _} = ToolLease.authorize(token, call("another-session"))
    assert {:error, _} = ToolLease.authorize(token, [call("own-session")])

    for name <- ["start_session", "record_verdict"] do
      request = put_in(call("own-session"), ["params", "name"], name)
      assert {:error, _} = ToolLease.authorize(token, request)
    end

    ToolLease.revoke(token)

    for method <- ["initialize", "tools/list", "tools/call", "prompts/get"] do
      assert %{error: %{message: "Question Tool lease revoked"}} =
               MCP.dispatch_leased(token, Map.put(call("own-session"), "method", method))
    end

    expired = ToolLease.issue(self(), "question", "own-session", 0)

    assert {:error, "Question Tool lease expired"} =
             ToolLease.authorize(expired, call("own-session"))
  end

  test "owner death closes the capability without waiting for a cleanup tick" do
    owner =
      spawn(fn ->
        receive do
          :stop -> :ok
        end
      end)

    ref = Process.monitor(owner)
    token = ToolLease.issue(owner, "question", "session", 60_000)
    send(owner, :stop)
    assert_receive {:DOWN, ^ref, :process, ^owner, _}
    assert {:error, _} = ToolLease.authorize(token, call("session"))
  end

  test "leased endpoint retains loopback protection and scoped discovery" do
    token = ToolLease.issue(self(), "question", "session", 60_000)

    response =
      Plug.Test.conn(
        :post,
        "http://localhost/analysis/mcp/#{token}",
        Jason.encode!(%{"jsonrpc" => "2.0", "id" => 1, "method" => "tools/list"})
      )
      |> Plug.Conn.put_req_header("content-type", "application/json")
      |> WeGoNextWeb.Plugs.AnalysisMCP.call([])

    assert response.status == 200
    port = WeGoNextWeb.Endpoint.config(:http)[:port]

    assert {:ok, %{status: 200, body: %{"result" => %{"tools" => [_ | _]}}}} =
             Req.post("http://127.0.0.1:#{port}/analysis/mcp/#{token}",
               json: %{"jsonrpc" => "2.0", "id" => 1, "method" => "tools/list"}
             )

    names =
      response.resp_body
      |> Jason.decode!()
      |> get_in(["result", "tools"])
      |> Enum.map(& &1["name"])

    assert "list_pulls" in names
    refute "start_session" in names
    refute "record_verdict" in names
    ToolLease.revoke(token)
  end
end
