defmodule WeGoNext.Bronze.LogPath do
  @moduledoc "Finds a catalogued log for IO without changing its provenance."

  import Ecto.Query
  alias WeGoNext.Accounts.User
  alias WeGoNext.Bronze.{FileFingerprint, FingerprintLifecycle}
  alias WeGoNext.{CombatLogFile, Repo}

  @doc "Look up a newly discovered path before registering another copy of a moved log."
  def existing(path, user_id) do
    folder = logs_folder(user_id)

    matches =
      Repo.all_by(CombatLogFile, user_id: user_id)
      |> Enum.filter(&(path in candidates(&1.file_path, folder)))
      |> Enum.map(&{&1, resolve(&1, folder)})
      |> Enum.filter(fn {_, result} -> result in [{:ok, path}, {:error, :ambiguous}] end)

    case matches do
      [] -> {:ok, nil}
      [{row, {:ok, ^path}}] -> {:ok, row}
      _ -> {:error, :ambiguous}
    end
  end

  def stat(row) do
    with {:ok, path} <- resolve(row), do: File.stat(path)
  end

  def path_or_nil(row) do
    case resolve(row) do
      {:ok, path} -> path
      {:error, _} -> nil
    end
  end

  def resolve(row), do: resolve(row, logs_folder(Map.get(row, :user_id)))

  defp logs_folder(nil), do: nil

  defp logs_folder(user_id),
    do: Repo.one(from(u in User, where: u.id == ^user_id, select: u.wow_logs_path))

  def resolve(row, folder) do
    candidates =
      for path <- candidates(row.file_path, folder),
          {:ok, %{type: :regular, size: size}} <- [File.stat(path)],
          do: {path, size}

    case Enum.filter(candidates, &matches?(row, &1)) do
      [{path, _}] -> {:ok, path}
      [] when candidates == [] -> {:error, :missing}
      [] -> {:error, :identity_mismatch}
      _ -> {:error, :ambiguous}
    end
  end

  defp candidates(path, folder) when folder in [nil, ""], do: [path]

  defp candidates(path, folder) do
    name = path |> Path.basename() |> String.replace_prefix("Archive-", "")
    live = Path.join(folder, name)
    archive = Path.join([folder, "warcraftlogsarchive", "Archive-" <> name])
    Enum.uniq_by([path, live, archive], &Path.expand/1)
  end

  # The original live log can still change inside its provisional window.
  # A replacement must always prove the recorded prefix, even for a short head.
  defp matches?(%{file_path: path, source: :live, head_bytes: n}, {path, _}) when n in 0..4095,
    do: true

  defp matches?(%{file_path: old, last_parsed_byte: offset}, {path, size})
       when path != old and is_integer(offset) and size < offset, do: false

  defp matches?(row, {path, size}) do
    case FingerprintLifecycle.state(Map.put_new(row, :head_sha256, nil)) do
      :empty ->
        path == row.file_path or size == Map.get(row, :file_size)

      :provisional ->
        same_digest?(FileFingerprint.read(path, row.head_bytes), row)

      _ ->
        same_digest?(FileFingerprint.read(path), row)
    end
  end

  defp same_digest?({:ok, head}, row), do: head.head_sha256 == row.head_sha256
  defp same_digest?(_, _), do: false
end
