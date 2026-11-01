defmodule WeGoNextWeb.AnalysisEntry do
  @moduledoc "Scoped entry URLs and allowlisted picker return locations. Never accepts external redirects."
  use WeGoNextWeb, :verified_routes
  import Ecto.Query
  alias WeGoNext.{CombatLogFile, Repo}
  alias WeGoNext.Analysis.Page
  alias WeGoNext.Gold.DimEncounter

  def picker(params, origin),
    do: ~p"/analysis?#{Map.merge(params, %{picker: "1", return_to: origin})}"

  def origin(value) when is_binary(value) do
    uri = URI.parse(value)

    if is_nil(uri.scheme) and is_nil(uri.host) and is_nil(uri.fragment) and
         not String.contains?(value, ["\\", "\r", "\n"]) and
         (uri.path in ["/tonight", "/failures"] or
            Regex.match?(~r{\A/encounters/[a-zA-Z0-9_-]+\z}, uri.path || "")),
       do: value
  end

  def origin(_), do: nil

  def pull(source_key, user_id) do
    with %DimEncounter{source_file_path: path} = dim when is_binary(path) <-
           Repo.get_by(DimEncounter, source_encounter_key: source_key),
         %CombatLogFile{} = log <-
           Repo.one(
             from(l in CombatLogFile,
               where: l.user_id == ^user_id and l.file_path == ^dim.source_file_path,
               limit: 1
             )
           ),
         scope when not is_nil(scope) <-
           Enum.find(Page.scopes(log, []), &(dim.id in (&1.scope["pull_ids"] || []))) do
      %{log: log, scope: scope}
    else
      _ -> nil
    end
  end

  def mechanic_scope(scopes, nil, _), do: scopes
  def mechanic_scope([], _, _), do: []

  def mechanic_scope([night | _] = scopes, mechanic, boss) do
    scope = Map.put(night.scope, "mechanic", mechanic)
    scope = if boss in [nil, ""], do: scope, else: Map.put(scope, "boss", boss)
    key = "mechanic:#{Jason.encode!(scope)}"
    entry = %{key: key, label: "Mechanic · #{mechanic}", depth: 1, scope: scope}
    Enum.uniq_by(scopes ++ [entry], & &1.key)
  end

  def destination(nil, log, question), do: ~p"/analysis?#{%{log: log.id, question: question.id}}"

  def destination(origin, log, question) do
    case URI.parse(origin).path do
      "/encounters/" <> _ ->
        uri = URI.parse(origin)
        params = URI.decode_query(uri.query || "") |> Map.put("analysis", question.id)
        URI.to_string(%{uri | query: URI.encode_query(params)})

      _ ->
        destination(nil, log, question)
    end
  end
end
