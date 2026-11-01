defmodule WeGoNext.Analysis.ToolLease do
  @moduledoc "Ephemeral question capability. Revocation and admission are serialized; owner death and deadlines fail closed."
  use GenServer
  alias WeGoNext.Analysis.Registry

  def start_link(_), do: GenServer.start_link(__MODULE__, %{}, name: __MODULE__)

  def issue(owner, question_id, session_id, timeout_ms) do
    GenServer.call(__MODULE__, {:issue, owner, question_id, session_id, timeout_ms})
  end

  def revoke(nil), do: :ok
  def revoke(token), do: GenServer.call(__MODULE__, {:revoke, token})
  def authorize(token, request), do: GenServer.call(__MODULE__, {:authorize, token, request})

  def definitions do
    Enum.reject(Registry.definitions(), &(&1.name in ["start_session", "record_verdict"]))
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:issue, owner, question, session, timeout}, _, state) do
    token = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)

    lease = %{
      owner: owner,
      monitor: Process.monitor(owner),
      question: question,
      session: session,
      deadline: now() + timeout
    }

    {:reply, token, Map.put(state, token, lease)}
  end

  def handle_call({:revoke, token}, _, state) do
    {lease, state} = Map.pop(state, token)
    if lease, do: Process.demonitor(lease.monitor, [:flush])
    {:reply, :ok, state}
  end

  def handle_call({:authorize, token, request}, _, state) do
    result =
      case state[token] do
        %{deadline: deadline, owner: owner} = lease ->
          if now() < deadline and Process.alive?(owner),
            do: scope(request, lease.session),
            else: {:error, "Question Tool lease expired"}

        _ ->
          {:error, "Question Tool lease revoked"}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_info({:DOWN, ref, :process, _, _}, state) do
    {:noreply, Map.reject(state, fn {_, lease} -> lease.monitor == ref end)}
  end

  defp scope(
         %{"method" => "tools/call", "params" => %{"name" => name} = params} = request,
         session
       ) do
    args = Map.get(params, "arguments", %{})

    cond do
      not is_map(args) ->
        {:error, "Tool arguments must be an object"}

      name not in Enum.map(definitions(), & &1.name) ->
        {:error, "Tool not available to this question"}

      Map.has_key?(args, "session_id") and args["session_id"] != session ->
        {:error, "Tool session outside question scope"}

      true ->
        {:ok,
         %{
           request
           | "params" => Map.put(params, "arguments", Map.put(args, "session_id", session))
         }}
    end
  end

  defp scope(%{"method" => method} = request, _)
       when method in ["initialize", "notifications/initialized", "ping", "tools/list"],
       do: {:ok, request}

  defp scope(_, _), do: {:error, "Method not available to this question"}
  defp now, do: System.monotonic_time(:millisecond)
end
