defmodule WeGoNext.Tonight.OpenPull do
  @moduledoc "Reads only uncommitted boundary metadata; never advances the ingest offset."

  def read(file) do
    with {:ok, path} <- WeGoNext.Bronze.LogPath.resolve(file),
         {:ok, io} <- File.open(path, [:read, :binary]) do
      try do
        offset = file.last_parsed_byte || 0
        {:ok, _} = :file.position(io, offset)
        io |> IO.binstream(:line) |> Enum.reduce({nil, offset}, &line/2) |> elem(0)
      after
        File.close(io)
      end
    else
      {:error, _} -> nil
    end
  end

  defp line(line, {current, offset}) do
    next =
      if String.ends_with?(line, "\n") do
        boundary(line, current, offset)
      else
        current
      end

    {next, offset + byte_size(line)}
  end

  defp boundary(line, current, offset) do
    cond do
      String.contains?(line, "  ENCOUNTER_START,") ->
        case Regex.run(~r/  ENCOUNTER_START,[^,]+,"([^"]+)"/, line) do
          [_, name] -> %{start_byte: offset, name: name}
          _ -> current
        end

      String.contains?(line, "  ENCOUNTER_END,") ->
        nil

      true ->
        current
    end
  end
end
