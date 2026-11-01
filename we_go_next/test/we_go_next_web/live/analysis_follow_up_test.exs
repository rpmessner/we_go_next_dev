defmodule WeGoNextWeb.AnalysisFollowUpTest do
  use WeGoNextWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias WeGoNext.{Analysis, CombatLogFile, Repo}

  setup do
    user = WeGoNext.Accounts.get_or_create_default_user()

    log =
      Repo.insert!(%CombatLogFile{
        user_id: user.id,
        file_path: "/follow-up.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    {:ok, session} = Analysis.start_session(%{"log" => to_string(log.id)})

    question =
      Repo.insert!(%Analysis.Question{
        session_id: session.id,
        scope: %{"log" => log.id},
        text: "Why did we wipe?",
        model: session.model,
        state: "answered",
        answer: "Kahnu died first [deaths]."
      })

    %{log: log, question: question}
  end

  test "unscoped questions and cross-scope follow-ups are rejected before starting a runner", %{
    log: log,
    question: q
  } do
    Req.Test.set_req_test_to_shared()
    Req.Test.stub(__MODULE__, &Plug.Conn.send_resp(&1, 500, "No model allowed"))

    for scope <- [%{}, %{"log" => nil}, %{"log" => "  "}] do
      assert {:error, "Every question needs an explicit log scope"} =
               Analysis.ask(scope, "Why?", req_options: [plug: {Req.Test, __MODULE__}])
    end

    for scope <- [%{"log" => log.id, "mechanic" => "Wrong scope"}, %{"log" => log.id + 1}] do
      assert {:error, "A follow-up must keep its answered parent's scope"} =
               Analysis.ask(scope, "Who next?", parent_question_id: q.id)
    end

    other_log =
      Repo.insert!(%CombatLogFile{
        user_id: log.user_id,
        file_path: "/other-follow-up.txt",
        last_parsed_at: ~U[2026-09-07 23:00:00Z]
      })

    {:ok, other_session} = Analysis.start_session(%{"log" => to_string(other_log.id)})
    Req.Test.set_req_test_to_shared()
    Req.Test.stub(__MODULE__, &Plug.Conn.send_resp(&1, 500, "No model allowed"))

    assert {:error, "Question scope must match its Analysis session's log"} =
             Analysis.ask(q.scope, "Who next?",
               parent_question_id: q.id,
               session_id: other_session.id,
               req_options: [plug: {Req.Test, __MODULE__}]
             )

    assert Repo.aggregate(Analysis.Question, :count) == 1
    assert Repo.aggregate(Analysis.Session, :count) == 2
  end

  test "saved mechanic questions retain an explicit scope in the tree and breadcrumb", %{
    conn: conn,
    log: log,
    question: q
  } do
    mechanic =
      Repo.insert!(%Analysis.Question{
        session_id: q.session_id,
        scope: %{"log" => log.id, "mechanic" => "Eternal Venom"},
        text: "Was this mechanic repeated?",
        model: q.model,
        state: "answered",
        answer: "Check the scoped evidence."
      })

    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{mechanic.id}")
    assert has_element?(view, "#question-tree", "Mechanic · Eternal Venom")
    assert has_element?(view, "#analysis-breadcrumb", "Mechanic · Eternal Venom")
    view |> element("#ask-follow-up") |> render_click()
    view |> element("#choose-free-text") |> render_click()
    assert has_element?(view, "#follow-up-context", mechanic.text)
  end

  test "cancel on a follow-up picker preserves the answer and review tab", %{
    conn: conn,
    log: log,
    question: q
  } do
    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")
    view |> element("#tab-checked") |> render_click()
    view |> element("#ask-follow-up") |> render_click()
    assert has_element?(view, "#question-picker")
    view |> element("#cancel-question-picker") |> render_click()
    assert has_element?(view, "#analysis-checked")
    refute has_element?(view, "#follow-up-context")
    assert has_element?(view, "#selected-question", q.text)
  end

  test "a follow-up inherits scope and parent context, nests in the tree, and restores on reload",
       %{conn: conn, log: log, question: q} do
    old_key = System.get_env("ANTHROPIC_API_KEY")
    System.put_env("ANTHROPIC_API_KEY", "stub-not-a-secret")

    Application.put_env(:we_go_next, :analysis_question_options,
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    Req.Test.set_req_test_to_shared()
    owner = self()

    Req.Test.expect(__MODULE__, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      send(owner, {:request_body, Jason.decode!(body)})

      events = [
        %{"type" => "message_start", "message" => %{"usage" => %{}}},
        %{
          "type" => "content_block_start",
          "index" => 0,
          "content_block" => %{"type" => "text", "text" => "The tank died next [inference]."}
        },
        %{"type" => "message_delta", "delta" => %{"stop_reason" => "end_turn"}, "usage" => %{}},
        %{"type" => "message_stop"}
      ]

      Plug.Conn.send_resp(
        conn,
        200,
        Enum.map_join(events, "", &("data: " <> Jason.encode!(&1) <> "\n\n"))
      )
    end)

    on_exit(fn ->
      Application.delete_env(:we_go_next, :analysis_question_options)

      if old_key,
        do: System.put_env("ANTHROPIC_API_KEY", old_key),
        else: System.delete_env("ANTHROPIC_API_KEY")
    end)

    {:ok, view, _} = live(conn, "/analysis?log=#{log.id}&question=#{q.id}")
    view |> element("#ask-follow-up") |> render_click()
    view |> element("#choose-free-text") |> render_click()
    assert has_element?(view, "#follow-up-context", q.text)

    view
    |> form("#ask-question", question: %{text: "Who died next?", model: "claude-opus-5-5"})
    |> render_submit()

    assert_receive {:request_body, body}, 5000

    assert Enum.any?(body["messages"], fn m ->
             Enum.any?(m["content"], &(&1["text"] == q.answer))
           end)

    child = Repo.all(Analysis.Question) |> Enum.find(&(&1.id != q.id))
    assert Map.get(child, :parent_question_id) == q.id
    assert child.scope == q.scope
    assert has_element?(view, "#question-#{child.id}[data-parent-question='#{q.id}']")
    assert has_element?(view, "#analysis-breadcrumb", q.text)
    assert has_element?(view, "#analysis-breadcrumb", "Who died next?")
    {:ok, restored, _} = live(conn, "/analysis?log=#{log.id}&question=#{child.id}")
    assert has_element?(restored, "#analysis-breadcrumb a[href*='question=#{q.id}']")
    Req.Test.verify!()
  end
end
