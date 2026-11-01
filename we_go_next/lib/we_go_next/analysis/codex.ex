defmodule WeGoNext.Analysis.Codex do
  @moduledoc "Subscription Codex app-server adapter. Limits apply to a whole question; cost is unknown."
  @behaviour WeGoNext.Analysis.Provider
  alias WeGoNext.Analysis.ToolLease

  @impl true
  def request(system, messages, model, notify, opts \\ []) do
    with budget when is_integer(budget) and budget > 0 <- opts[:token_budget],
         url when is_binary(url) <- opts[:mcp_url],
         {:ok, _} <- ToolLease.authorize(opts[:tool_lease], %{"method" => "ping"}) do
      python = System.find_executable("python3")
      script = Application.app_dir(:we_go_next, "priv/codex_bridge.py")
      executable = codex_executable()

      port =
        Port.open({:spawn_executable, python}, [
          :binary,
          :exit_status,
          {:line, 1_048_576},
          args: [script],
          env: [
            {~c"OPENAI_API_KEY", false},
            {~c"CHATGPT_API_KEY", false},
            {~c"PATH",
             String.to_charlist(Path.dirname(executable) <> ":" <> System.get_env("PATH", ""))}
          ]
        ])

      config = %{
        system: system,
        prompt: Jason.encode!(messages),
        model: model,
        executable: executable,
        mcp_url: url,
        token_budget: budget,
        timeout_ms: Keyword.get(opts, :timeout_ms, 600_000)
      }

      config = Map.merge(config, Map.new(Keyword.get(opts, :codex_test_config, [])))
      Port.command(port, Jason.encode!(config) <> "\n")
      owner_ref = Process.monitor(opts[:question_owner] || self())

      opts =
        Keyword.put(
          opts,
          :deadline,
          System.monotonic_time(:millisecond) + Keyword.get(opts, :timeout_ms, 600_000)
        )

      try do
        receive_events(
          port,
          "",
          %{final_text: nil, usage: unknown_usage()},
          notify,
          Keyword.put(opts, :transport_port, port)
        )
      after
        Process.demonitor(owner_ref, [:flush])
        if Port.info(port), do: Port.close(port)
      end
    else
      _ -> {:error, "Codex requires a positive whole-question token budget and Tool lease"}
    end
  rescue
    _ -> {:error, "Codex transport unavailable"}
  end

  # Codex launches with HOME masked or replaced, so a version-manager shim
  # (asdf reads ~/.tool-versions) cannot pick a version. Resolve the real
  # binary with the operator's HOME, and put its directory, which holds the
  # matching node, first on PATH.
  defp codex_executable do
    Application.get_env(:we_go_next, :codex_executable) ||
      case System.find_executable("codex") do
        nil -> "codex"
        path -> if String.contains?(path, "/shims/"), do: shim_target(path), else: path
      end
  end

  defp shim_target(shim) do
    case System.cmd("asdf", ["which", "codex"], stderr_to_stdout: true) do
      {out, 0} -> if File.exists?(String.trim(out)), do: String.trim(out), else: shim
      _ -> shim
    end
  rescue
    _ -> shim
  end

  defp receive_events(port, buffer, state, notify, opts) do
    receive do
      :cancel ->
        stop_transport(port, opts)
        {:error, "Codex question interrupted"}

      {:DOWN, _, :process, _, _} ->
        stop_transport(port, opts)
        {:error, "Codex question owner stopped"}

      {^port, {:data, {:noeol, part}}} ->
        receive_events(port, buffer <> part, state, notify, opts)

      {^port, {:data, {:eol, line}}} ->
        case event(Jason.decode!(buffer <> line), state, notify, opts) do
          {:next, state} -> receive_events(port, "", state, notify, opts)
          result -> result
        end

      {^port, {:exit_status, _}} ->
        {:error, "Codex exited without a completed answer"}
    after
      max(0, opts[:deadline] - System.monotonic_time(:millisecond)) ->
        notify.(:wall_timeout)
        stop_transport(port, opts)
        {:error, "Codex question wall-time limit reached"}
    end
  end

  defp stop_transport(port, opts) do
    ToolLease.revoke(opts[:tool_lease])
    Port.command(port, "cancel\n")
    await_exit(port)
  end

  defp await_exit(port) do
    receive do
      {^port, {:exit_status, _}} -> :ok
      {^port, {:data, _}} -> await_exit(port)
    after
      4_000 -> :timeout
    end
  end

  defp event(%{"delta" => text}, state, notify, _) do
    notify.({:text_delta, text})
    {:next, state}
  end

  defp event(%{"usage" => usage}, state, notify, opts) do
    normalized =
      Map.merge(unknown_usage(), %{
        "input_tokens" => usage["inputTokens"] || 0,
        "output_tokens" => usage["outputTokens"] || 0,
        "cached_input_tokens" => usage["cachedInputTokens"] || 0,
        "reasoning_output_tokens" => usage["reasoningOutputTokens"] || 0,
        "total_tokens" => usage["totalTokens"] || 0,
        "codex_usage" => usage
      })

    notify.({:usage, normalized})
    state = %{state | usage: normalized}

    if normalized["total_tokens"] >= opts[:token_budget],
      do: event(%{"budget_exceeded" => true}, state, notify, opts),
      else: {:next, state}
  end

  defp event(%{"budget_exceeded" => true}, _state, notify, opts) do
    ToolLease.revoke(opts[:tool_lease])
    notify.(:budget_exceeded)
    await_exit(opts[:transport_port])
    {:error, "Codex question token budget exceeded"}
  end

  defp event(
         %{"item_event" => "item/completed", "item" => %{"type" => "mcpToolCall"} = item},
         state,
         notify,
         _
       ) do
    notify.({:codex_tool, item})
    {:next, state}
  end

  defp event(
         %{
           "item_event" => "item/completed",
           "item" => %{"type" => "agentMessage", "text" => text} = item
         },
         state,
         _,
         _
       ) do
    if item["phase"] == "commentary",
      do: {:next, state},
      else: {:next, %{state | final_text: text}}
  end

  defp event(%{"item_event" => _, "item" => _}, state, _, _), do: {:next, state}
  defp event(%{"error" => reason}, _, _, _), do: {:error, reason}

  defp event(
         %{"completed" => "completed"},
         %{final_text: text, usage: %{"total_tokens" => _}} = state,
         _,
         _
       )
       when is_binary(text) do
    {:ok,
     %{
       "content" => [%{"type" => "text", "text" => text}],
       "stop_reason" => "end_turn",
       "usage" => state.usage
     }}
  end

  defp event(%{"completed" => _}, _, _, _), do: {:error, "Codex question interrupted or failed"}
  defp unknown_usage, do: %{"cost_usd" => nil, "cost_kind" => "unknown", "provider" => "codex"}
end
