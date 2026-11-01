defmodule WeGoNext.Bronze.FileFingerprint do
  @moduledoc "Small file fingerprints used to recognize moved combat logs cheaply."

  @head_bytes 4_096

  @doc "Returns the SHA-256 digest of the first 4 KB as lowercase hex."
  def head_sha256(file_path) do
    with {:ok, head} <- read(file_path), do: {:ok, head.head_sha256}
  end

  @doc "Reads a bounded prefix and records the actual byte count, not a stat-size estimate."
  def read(file_path, bytes \\ @head_bytes) when bytes in 0..@head_bytes do
    case File.open(file_path, [:read, :binary], &read_head(&1, bytes)) do
      {:ok, result} -> result
      {:error, reason} -> {:error, reason}
    end
  end

  defp read_head(file, bytes) do
    case IO.binread(file, bytes) do
      data when is_binary(data) -> {:ok, fingerprint(data)}
      :eof -> {:ok, fingerprint("")}
      {:error, reason} -> {:error, reason}
    end
  end

  defp fingerprint(data) do
    %{
      head_bytes: byte_size(data),
      head_sha256: Base.encode16(:crypto.hash(:sha256, data), case: :lower)
    }
  end
end
