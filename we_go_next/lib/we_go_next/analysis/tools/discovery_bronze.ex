defmodule WeGoNext.Analysis.Tools.DiscoveryBronze do
  @moduledoc false
  alias WeGoNext.CombatLogParser
  @damage ~w(SPELL_DAMAGE SPELL_PERIODIC_DAMAGE RANGE_DAMAGE)
  @window_ms 1000

  def empty(status) do
    %{
      status: status,
      st: 0,
      aoe: 0,
      unknown: 0,
      targets: [],
      clusters: [],
      matched_hits: 0,
      cast_sample: nil
    }
  end

  def read(path, %{start_byte: start, end_byte: finish}, spells)
      when is_integer(start) and is_integer(finish) and finish > start do
    with {:ok, file} <- File.open(path, [:read, :binary, :raw]) do
      try do
        with {:ok, %{size: size}} <- File.stat(path),
             true <- size >= finish,
             {:ok, prefix} <- :file.pread(file, start, min(256, finish - start)),
             [origin, _] <- String.split(prefix, "  ", parts: 2),
             {:ok, events} <-
               CombatLogParser.parse_events_filtered(path, start, finish, origin, %{
                 spell_ids: spells,
                 event_types: ["SPELL_CAST_SUCCESS" | @damage]
               }) do
          {:ok, summarize(events, file, finish)}
        else
          _ -> {:error, :invalid_bronze_range}
        end
      after
        File.close(file)
      end
    end
  end

  def read(_, _, _), do: {:error, :missing_bronze_range}

  defp summarize(events, file, finish) do
    casts =
      events
      |> Enum.filter(&(&1.type == "SPELL_CAST_SUCCESS"))
      |> Enum.group_by(&{&1.source_guid, &1.spell_id})

    events
    |> Enum.filter(&(&1.type in @damage and String.starts_with?(&1.target_guid, "Player-")))
    |> Enum.group_by(& &1.spell_id)
    |> Map.new(fn {spell, hits} -> {spell, summarize_spell(hits, casts, file, finish)} end)
  end

  defp summarize_spell(hits, casts, file, finish) do
    suffixes = Enum.frequencies_by(hits, &suffix(file, &1.byte_offset, finish))
    matched = Enum.group_by(hits, &match_cast(&1, casts)) |> Map.delete(nil)
    sample = matched |> Map.keys() |> Enum.sort() |> List.first()

    Map.merge(empty("available"), %{
      st: Map.get(suffixes, "ST", 0),
      aoe: Map.get(suffixes, "AOE", 0),
      unknown: Map.get(suffixes, nil, 0),
      clusters:
        hits
        |> Enum.group_by(&{&1.source_guid, &1.timestamp})
        |> Map.values()
        |> Enum.map(fn rows -> rows |> Enum.uniq_by(& &1.target_guid) |> length() end),
      targets:
        Enum.map(matched, fn {_, rows} -> rows |> Enum.uniq_by(& &1.target_guid) |> length() end),
      matched_hits: matched |> Map.values() |> Enum.sum_by(&length/1),
      cast_sample: cast_sample(sample)
    })
  end

  # Read only the selected hit's line, not another full bronze pass. Damage
  # lines are short; an overlong/truncated line is unknown, never guessed.
  defp suffix(file, offset, finish) do
    with {:ok, bytes} <- :file.pread(file, offset, min(2048, finish - offset)),
         [line, _] <- String.split(bytes, "\n", parts: 2),
         value when value in ["ST", "AOE"] <-
           line |> String.trim_trailing("\r") |> String.split(",") |> List.last() do
      value
    else
      _ -> nil
    end
  end

  defp match_cast(%{type: "SPELL_PERIODIC_DAMAGE"}, _), do: nil

  defp match_cast(hit, casts) do
    matches =
      casts
      |> Map.get({hit.source_guid, hit.spell_id}, [])
      |> Enum.filter(fn cast ->
        delta = round((hit.time_into_fight - cast.time_into_fight) * 1000)
        delta >= 0 and delta <= @window_ms and cast.byte_offset < hit.byte_offset
      end)

    case matches do
      [cast] -> {cast.byte_offset, cast.timestamp, cast.source_guid}
      _ -> nil
    end
  end

  defp cast_sample(nil), do: nil

  defp cast_sample({offset, timestamp, source}),
    do: %{
      byte_offset: offset,
      timestamp: timestamp,
      source_guid: source,
      match_window_ms: @window_ms
    }
end
