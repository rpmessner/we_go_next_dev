defmodule WeGoNextWeb.TonightLiveTest do
  use WeGoNextWeb.ConnCase, async: false
  alias WeGoNext.{Accounts, CombatLogFile}

  test "old-rules checks stay stale and short resets disappear; another log cannot inject a card",
       %{conn: conn} do
    user = Accounts.get_or_create_default_user()

    file =
      Repo.insert!(%CombatLogFile{user_id: user.id, file_path: "/_forever_/Logs/tonight.txt"})

    {:ok, view, _} = live(conn, "/tonight?log=#{file.id}")
    meta = %{start_byte: 1, name: "Forever boss"}

    for event <- [:encounter_end, :imported, :projected, :built] do
      send(view.pid, {:pull_pipeline, file.id, event, meta})
    end

    assert has_element?(view, "article[data-phase=checking]")
    send(view.pid, :rules_changed)
    send(view.pid, {:pull_pipeline, file.id, :check_failed, Map.put(meta, :error, "old result")})
    assert has_element?(view, "article[data-phase=stale]")
    refute has_element?(view, "article[data-phase=ready_partial]")

    reset = %{start_byte: 2, name: "Short reset", fight_time_ms: 9999, success: false}
    send(view.pid, {:pull_pipeline, file.id, :encounter_end, reset})
    send(view.pid, {:pull_pipeline, file.id, :imported_short_reset, reset})
    refute has_element?(view, "#pull-2")
    send(view.pid, {:pull_pipeline, file.id, :projected, reset})
    send(view.pid, {:pull_pipeline, file.id, :built, reset})
    refute has_element?(view, "#pull-2")
    send(view.pid, {:pull_pipeline, file.id + 1, :encounter_end, reset})
    refute has_element?(view, "#pull-2")
  end

  test "failure is visible rather than a ready card", %{conn: conn} do
    user = Accounts.get_or_create_default_user()

    file =
      Repo.insert!(%CombatLogFile{user_id: user.id, file_path: "/_forever_/Logs/failure.txt"})

    {:ok, view, _} = live(conn, "/tonight?log=#{file.id}")
    meta = %{start_byte: 1, name: "Forever boss", error: "silver projection failed"}
    send(view.pid, {:pull_pipeline, file.id, :encounter_end, meta})
    send(view.pid, {:pull_pipeline, file.id, :step_failed, meta})

    assert has_element?(
             view,
             "article[data-phase=failed] [role=alert]",
             "silver projection failed"
           )

    refute has_element?(view, "article[data-phase=ready]")
  end
end
