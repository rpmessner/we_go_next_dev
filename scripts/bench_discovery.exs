# From we_go_next/:
# MIX_ENV=dev mix run --no-start ../scripts/bench_discovery.exs LOG_ID PULL_ID...
# Example (real dev DB + original /mnt/e archive, no /tmp copy):
# MIX_ENV=dev mix run --no-start ../scripts/bench_discovery.exs 30 445 446 447 448 449 450 451 452
# Profiles the first pull, selected pulls and whole session through the real
# executor. Fails above 3000 ms (override DISCOVERY_BUDGET_MS for slower hosts).
# DISCOVERY_DRAIN=1 also verifies every night continuation against the 5000 ms
# executor boundary. Never starts app workers, imports, audits or writes.

Logger.configure(level: :warning)
[log_id | selected] = System.argv() |> Enum.map(&String.to_integer/1)
true = selected != []

{:ok, _} = Application.ensure_all_started(:ecto_sql)
{:ok, _} = Application.ensure_all_started(:postgrex)
config = Application.fetch_env!(:we_go_next, WeGoNext.Repo)
parameters = Keyword.get(config, :parameters, [])

config =
  Keyword.put(config, :parameters, Keyword.put(parameters, :default_transaction_read_only, "on"))

Application.put_env(:we_go_next, WeGoNext.Repo, config)
{:ok, _} = WeGoNext.Repo.start_link()
{:ok, _} = Task.Supervisor.start_link(name: WeGoNext.Analysis.TaskSupervisor)

alias WeGoNext.Analysis.{Executor, ReadModel, Session}
alias WeGoNext.Analysis.Tools.Discovery
alias WeGoNext.Repo

[["on"]] = Repo.query!("SHOW transaction_read_only").rows
session = %Session{id: 0, combat_log_file_id: log_id}
path = ReadModel.log(session).file_path
IO.puts("Read-only database: #{Repo.config()[:database]}; log #{log_id}: #{path}")
IO.puts("Session pulls: #{length(ReadModel.pulls(session))}")
budget = System.get_env("DISCOVERY_BUDGET_MS", "3000") |> String.to_integer()

for {label, args} <- [
      {"single", %{"pulls" => [hd(selected)]}},
      {"selected", %{"pulls" => selected}},
      {"night", %{}}
    ] do
  {us, result} = :timer.tc(fn -> Executor.run(Discovery, args, session) end)
  {:ok, page} = result
  bytes = byte_size(Jason.encode!(page))
  true = bytes <= 8192
  IO.puts("#{label}: #{Float.round(us / 1000, 1)} ms, #{length(page.data)} rows, #{bytes} bytes")
  if us > budget * 1000, do: raise("#{label} exceeded #{budget} ms discovery budget")
end

if System.get_env("DISCOVERY_DRAIN") == "1" do
  Stream.iterate(%{}, & &1)
  |> Enum.reduce_while(%{}, fn _, args ->
    {us, {:ok, page}} = :timer.tc(fn -> Executor.run(Discovery, args, session) end)
    true = byte_size(Jason.encode!(page)) <= 8192
    IO.puts("night continuation: #{Float.round(us / 1000, 1)} ms, #{length(page.data)} rows")

    if page.truncated,
      do: {:cont, %{"cursor" => page.next_cursor}},
      else: {:halt, :ok}
  end)
end
