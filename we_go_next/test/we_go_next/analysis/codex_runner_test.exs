defmodule WeGoNext.Analysis.CodexRunnerTest do
  use WeGoNext.DataCase, async: false
  import Ecto.Query
  alias WeGoNext.{Analysis, CombatLogFile, Repo}
  alias WeGoNext.Analysis.{Message, QuestionRunner, ToolCall, ToolLease, MCP}

  setup do
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    user = Repo.insert!(%WeGoNext.Accounts.User{name: "codex-fixture"})

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/codex-offline.txt",
        last_parsed_at: ~U[2026-09-06 12:00:00Z]
      })

    %{scope: %{"log" => log.id, "boss" => "Sszorak"}}
  end

  test "subscription adapter uses the real leased endpoint and records Tools, answer, and unknown cost",
       %{scope: scope} do
    fixture = WeGoNext.CodexFixture.start()
    {q, pid} = ask(scope, fixture.opts)
    await(q.id, :answered)

    assert [%{tool: "list_pulls", args: args}] =
             Repo.all(from(t in ToolCall, where: t.session_id == ^q.session_id))

    assert args["session_id"] == q.session_id
    question = Analysis.get_question(q.id)
    assert question.answer == "Offline probe answer."
    assert question.lifecycle["regime"] == "question"
    assert question.lifecycle["recorded"] == 1
    assert question.lifecycle["token_used"] == 220
    refute question.lifecycle["lease_open"]
    assert question.lifecycle["turns"] == 0
    messages = Repo.all(from(m in Message, where: m.question_id == ^q.id, order_by: m.id))
    assert Enum.map(messages, & &1.role) == ["user", "assistant", "user", "assistant"]
    assert List.last(messages).usage["cost_kind"] == "unknown"
    assert List.last(messages).usage["cost_usd"] == nil
    ref = Process.monitor(pid)
    assert_receive {:DOWN, ^ref, :process, ^pid, _}
    refute File.exists?(fixture.marker)
  end

  test "reported whole-question token crossing revokes the endpoint and persists a limit, not an answer",
       %{scope: scope} do
    fixture = WeGoNext.CodexFixture.start()
    {q, _} = ask(scope, Keyword.put(fixture.opts, :token_budget, 1))
    await(q.id, :limit_hit)
    question = Analysis.get_question(q.id)
    assert question.answer == nil
    refute question.lifecycle["lease_open"]
    assert question.lifecycle["token_used"] >= 1
    assert question.lifecycle["usage"]["cost_kind"] == "unknown"
    assert question.lifecycle["usage"]["cost_usd"] == nil
  end

  test "cancel and wall timeout stop the worker and revoke question Tools", %{scope: scope} do
    for stop <- [:cancel, :timeout] do
      fixture = WeGoNext.CodexFixture.start(hold: true)

      opts =
        if stop == :timeout, do: Keyword.put(fixture.opts, :timeout_ms, 1500), else: fixture.opts

      {q, pid} = ask(scope, opts)
      port = fixture.fixture_port
      assert_receive {^port, {:data, {:eol, ~s({"request_started": true})}}}, 5_000
      {_, data} = :sys.get_state(pid)
      token = data.lease
      worker = data.task.pid
      monitor = Process.monitor(worker)
      assert {:ok, _} = ToolLease.authorize(token, %{"method" => "tools/list"})
      if stop == :cancel, do: assert(:ok == Analysis.question_event(q.id, :cancel))
      await(q.id, if(stop == :cancel, do: :cancelled, else: :limit_hit))
      assert_receive {:DOWN, ^monitor, :process, ^worker, _}, 5_000

      assert %{error: %{message: "Question Tool lease revoked"}} =
               MCP.dispatch_leased(token, %{"method" => "tools/list", "id" => 1})

      assert Analysis.get_question(q.id).answer == nil
    end
  end

  test "owner loss revokes Tools and stops the detached transport without paid replay", %{
    scope: scope
  } do
    fixture = WeGoNext.CodexFixture.start(hold: true)
    {q, pid} = ask(scope, fixture.opts)
    port = fixture.fixture_port
    assert_receive {^port, {:data, {:eol, ~s({"request_started": true})}}}, 5_000
    {_, data} = :sys.get_state(pid)
    worker = data.task.pid
    ref = Process.monitor(worker)
    token = data.lease
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^ref, :process, ^worker, _}, 6_000
    assert {:error, _} = ToolLease.authorize(token, %{"method" => "tools/list"})
    QuestionRunner.recover_orphans()
    assert Analysis.get_question(q.id).state == "failed"
    refute Analysis.get_question(q.id).lifecycle["lease_open"]
  end

  defp ask(scope, opts) do
    assert {:ok, q, pid} =
             Analysis.ask(
               scope,
               "Call list_pulls once then answer.",
               Keyword.merge(opts, model: "gpt-6-astra", subscribe: true)
             )

    {q, pid}
  end

  defp await(id, state) do
    receive do
      {:analysis_question, ^id, {:state, ^state}} ->
        :ok

      {:analysis_question, ^id, {:state, bad}} when bad in [:failed, :cancelled, :limit_hit] ->
        flunk("Unexpected terminal #{bad}: #{inspect(Analysis.get_question(id).error)}")

      {:analysis_question, ^id, _} ->
        await(id, state)
    after
      25_000 -> flunk("No #{state}: #{inspect(QuestionRunner.snapshot(id))}")
    end
  end
end
