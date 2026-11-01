defmodule WeGoNext.Bronze.FileFingerprintTest do
  use ExUnit.Case, async: true

  alias WeGoNext.Bronze.FileFingerprint

  test "head_sha256 hashes only the first 4 KB" do
    dir = temp_dir!()
    file_path = Path.join(dir, "WoWCombatLog-test.txt")
    content = String.duplicate("a", 4_096) <> "different tail"
    File.write!(file_path, content)

    expected =
      content
      |> binary_part(0, 4_096)
      |> sha256()

    assert FileFingerprint.head_sha256(file_path) == {:ok, expected}
    refute FileFingerprint.head_sha256(file_path) == {:ok, sha256(content)}
  end

  test "head_sha256 returns file errors" do
    assert {:error, :enoent} = FileFingerprint.head_sha256("/missing/wow/log.txt")
  end

  test "the sample records actual bytes independently of file size and binary contents" do
    path = Path.join(temp_dir!(), "sample.txt")

    for content <- ["", "short\r\n", <<0, 255, 13, 10>>, String.duplicate("x", 5000)] do
      File.write!(path, content)
      bytes = min(byte_size(content), 4096)
      expected = %{head_bytes: bytes, head_sha256: sha256(binary_part(content, 0, bytes))}
      assert FileFingerprint.read(path) == {:ok, expected}
      assert FileFingerprint.read(path, 0) == {:ok, %{head_bytes: 0, head_sha256: sha256("")}}
    end
  end

  defp temp_dir! do
    dir = Path.join(System.tmp_dir!(), "wgn-fingerprint-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    dir
  end

  defp sha256(data) do
    :sha256
    |> :crypto.hash(data)
    |> Base.encode16(case: :lower)
  end
end
