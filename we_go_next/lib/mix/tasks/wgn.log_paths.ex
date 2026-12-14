defmodule Mix.Tasks.Wgn.LogPaths do
  @shortdoc "Check imported combat log paths without starting the watcher"
  use Mix.Task

  import Ecto.Query
  alias WeGoNext.Bronze.LogPath
  alias WeGoNext.{CombatLogFile, Repo}

  @impl true
  def run([]) do
    Mix.Task.run("app.config")
    {:ok, _, _} = Ecto.Migrator.with_repo(Repo, &report/1)
  end

  defp report(repo) do
    logs =
      repo.all(
        from(l in CombatLogFile,
          join: u in assoc(l, :user),
          order_by: l.id,
          select: {l, u.wow_logs_path}
        ),
        log: false
      )

    resolved =
      Enum.count(logs, fn {log, folder} ->
        case LogPath.resolve(log, folder) do
          {:ok, _} ->
            true

          {:error, reason} ->
            Mix.shell().info("##{log.id} #{reason}: #{log.file_path}")
            false
        end
      end)

    Mix.shell().info(
      "Resolved #{resolved}/#{length(logs)} combat logs; #{length(logs) - resolved} unresolved."
    )
  end
end
