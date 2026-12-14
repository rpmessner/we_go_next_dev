defmodule Mix.Tasks.Statecharts do
  use Mix.Task

  @shortdoc "Check bounded TLA+ models and compiled StateTable transitions"
  @moduledoc """
  Runs TLC without starting the application. See docs/state-machines/coverage.md
  for the exact projections, model-only checks and tool versions.
  """
  @requirements ["compile"]

  alias WeGoNext.Analysis.QuestionLifecycle
  alias WeGoNext.Bronze.FingerprintLifecycle
  alias WeGoNext.FileIngest.Lifecycle, as: Ingest
  alias WeGoNext.FileWatchLifecycle
  alias WeGoNext.Rules.SyncFlow
  alias WeGoNext.Tonight.PullPipeline
  alias WeGoNextWeb.AnalysisLive.{DockState, PageState}

  @analysis "ai-analysis/statecharts"
  @models %{
    "#{@analysis}/pull-pipeline/PullPipeline" => PullPipeline,
    "state-machines/analysis-entry/Dock" => DockState,
    "state-machines/analysis-page/Spec" => PageState,
    "state-machines/app-flow/AppFlow" => nil,
    "state-machines/file-ingest/FileIngest" => Ingest,
    "state-machines/fingerprint/Spec" => FingerprintLifecycle,
    "state-machines/freshness/Spec" => nil,
    "state-machines/question-limits/Spec" => nil,
    "state-machines/question-runner/QuestionLifecycle" => QuestionLifecycle,
    "state-machines/ruleset-flow/RulesetFlow" => SyncFlow,
    "state-machines/watch/Watch" => FileWatchLifecycle
  }

  @impl true
  def run([]) do
    docs = Path.expand("../docs")
    check_inventory!(docs)
    tools = tools!()

    failures =
      Enum.flat_map(Enum.sort(@models), fn {path, table} ->
        mode = if is_nil(table), do: "TLC only", else: "phase transitions"
        Mix.shell().info("#{path}.tla (#{mode})")
        model = Path.join(docs, path)
        edges = check_model(model, table, tools)
        errors = check_table(docs, model, table, edges)
        for error <- errors, do: "#{path} #{inspect(table)}: #{inspect(error)}"
      end)

    if failures != [], do: Mix.raise(Enum.join(failures, "\n"))

    Mix.shell().info(
      "All #{map_size(@models)} models checked; no transition or matrix mismatches."
    )
  end

  defp check_inventory!(docs) do
    found =
      for root <- ["state-machines", @analysis],
          file <- Path.wildcard(Path.join([docs, root, "**/*.tla"])),
          not File.exists?(file) or File.lstat!(file).type != :symlink,
          do: Path.relative_to(file, docs) |> Path.rootname()

    unknown = found -- Map.keys(@models)
    if unknown != [], do: Mix.raise("Unregistered models: #{inspect(unknown)}")
  end

  defp tools! do
    jar =
      System.get_env("TLA2TOOLS") ||
        Path.join(mise!(["where", "http:tla2tools@1.7.4"]), "tla2tools.jar")

    java =
      System.get_env("JAVA") ||
        Path.join(
          mise!(["where", "java@" <> mise!(["latest", "--installed", "java"])]),
          "bin/java"
        )

    {Path.expand(java), Path.expand(jar)}
  end

  defp mise!(args) do
    case System.cmd("mise", args, stderr_to_stdout: true) do
      {path, 0} -> String.trim(path)
      {error, _} -> Mix.raise("Set JAVA and TLA2TOOLS to installed files. #{error}")
    end
  end

  defp check_model(model, table, tools) do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "statecharts-" <> Base.url_encode64(:crypto.strong_rand_bytes(12))
      )

    File.mkdir!(tmp)

    try do
      name = Path.basename(model)
      File.cp!(model <> ".tla", Path.join(tmp, name <> ".tla"))

      for {config, dump} <- configs(table, name), reduce: [] do
        edges ->
          File.cp!(
            Path.join(Path.dirname(model), config <> ".cfg"),
            Path.join(tmp, config <> ".cfg")
          )

          tlc!(tmp, tools, name, config, dump)
          if dump, do: graph!(Path.join(tmp, config <> ".dot")) ++ edges, else: edges
      end
    after
      File.rm_rf!(tmp)
    end
  end

  defp configs(QuestionLifecycle, name), do: [{name, true}, {"Codex", true}]
  defp configs(PageState, name), do: [{name, false}, {"Chart", true}]
  defp configs(table, name), do: [{name, not is_nil(table)}]

  defp tlc!(tmp, {java, jar}, name, config, dump) do
    graph = if dump, do: ["-dump", "dot,actionlabels", config <> ".dot"], else: []

    args =
      ["-Xmx1g", "-XX:+UseParallelGC", "-cp", jar, "tlc2.TLC", "-config", config] ++
        graph ++ [name]

    {output, status} = System.cmd(java, args, cd: tmp, stderr_to_stdout: true)
    count = Regex.run(~r/([\d,]+) distinct states found, 0 states left on queue/, output)

    unless status == 0 and count != nil and output =~ "No error has been found" do
      Mix.raise("#{name} (#{config}.cfg) TLC exit #{status}\n#{output}")
    end

    Mix.shell().info("  #{config}.cfg: TLC OK, #{List.last(count)} distinct states")
  end

  # TLC 1.7.4 writes signed fingerprints, escaped state labels and labelled
  # edges. Liveness checks also emit synthetic dashed stuttering edges.
  defp graph!(path) do
    dot = File.read!(path)
    nodes = Regex.scan(~r/^(-?\d+) \[label=".*?\bphase = \\"(\w+)\\"/m, dot)
    phases = Map.new(nodes, fn [_, id, phase] -> {id, phase} end)
    edges = Regex.scan(~r/^(-?\d+) -> (-?\d+) \[label="(\w+)"/m, dot)
    labelled = Regex.scan(~r/^-?\d+ -> -?\d+ (?!\[style="dashed"\])/m, dot)

    if edges == [] or length(edges) != length(labelled),
      do: Mix.raise("Missing or unsupported TLC action labels in #{path}")

    for [_, from, to, action] <- edges do
      {Map.fetch!(phases, from), Macro.underscore(action), Map.fetch!(phases, to)}
    end
  end

  defp check_table(_, _, nil, _), do: []

  defp check_table(docs, model, table, edges) do
    matrix =
      case table do
        QuestionLifecycle ->
          Path.join(docs, "#{@analysis}/question-lifecycle/implementation-matrix.md")

        DockState ->
          Path.join(Path.dirname(model), "dock-matrix.md")

        _ ->
          Path.join(Path.dirname(model), "implementation-matrix.md")
      end

    golden = if File.read!(matrix) == table.matrix(), do: [], else: [matrix_changed: matrix]

    transitions = Enum.flat_map(edges, &project(table, &1))
    rows = Enum.reject(table.rows(), &outside_model?(table, &1))
    golden ++ compare(transitions, rows)
  end

  # Normalise model actions, not destinations. The ingest Start action
  # chooses a mode nondeterministically; the caller supplies it as an event.
  defp project(PullPipeline, {from, "checks_done_on_old_rules", to}),
    do: [{from, "checks_done", to}, {from, "check_failed", to}]

  defp project(SyncFlow, {from, from, to}) when from in ["sync", "rebuild"],
    do: [{from, "succeeded", to}]

  defp project(SyncFlow, {from, "fail", to}), do: [{from, "failed", to}]

  defp project(Ingest, {from, "start", to}),
    do: [{from, String.replace_suffix(to, "ing", ""), to}]

  defp project(Ingest, {from, "finish", to}), do: [{from, "complete", to}]
  defp project(Ingest, {from, "fail", to}), do: [{from, "error", to}]

  defp project(QuestionLifecycle, {from, "continue_with_new_cap", to}),
    do: [{from, "continue", to}]

  defp project(QuestionLifecycle, {from, "token_budget_exceeded", to}),
    do: [{from, "budget_exceeded", to}]

  # Restart recreates the watcher; restore uses ordinary selection from idle.
  defp project(FileWatchLifecycle, {_, "restart", _}), do: []
  defp project(FileWatchLifecycle, {from, "select", to}), do: [{from, "watch", to}]
  defp project(FileWatchLifecycle, {from, "return", to}), do: [{from, "success", to}]
  defp project(FileWatchLifecycle, {from, "fail", to}), do: [{from, "failure", to}]
  defp project(FileWatchLifecycle, {from, "tick", to}), do: [{from, "expire", to}]

  defp project(_, edge), do: [edge]

  # Only local request tools enter calling_tool; see coverage.md for dispatch guards.
  defp outside_model?(QuestionLifecycle, {:calling_tool, :api_error, :question, :failed, _}),
    do: true

  defp outside_model?(QuestionLifecycle, {:calling_tool, :budget_exceeded, guard, :limit_hit, _})
       when guard in [:request, :question], do: true

  defp outside_model?(_, _), do: false

  @doc false
  def compare(edges, rows) do
    model = MapSet.new(for {from, _, to} = edge <- edges, from != to, do: edge)

    table =
      MapSet.new(
        for {from, event, _, to, _} <- rows,
            from != to,
            do: {to_string(from), to_string(event), to_string(to)}
      )

    missing = for edge <- Enum.sort(MapSet.difference(model, table)), do: {:model_only, edge}
    extra = for edge <- Enum.sort(MapSet.difference(table, model)), do: {:table_only, edge}
    missing ++ extra
  end
end
