defmodule WeGoNext.Tonight.OpenPullTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Tonight.OpenPull

  test "only complete boundary lines past the committed offset count" do
    path = Path.join(System.tmp_dir!(), "open-pull-#{System.unique_integer([:positive])}.txt")
    on_exit(fn -> File.rm!(path) end)
    committed = "old encounter data\r\n"
    start = "9/6/2026 12:00:00.000-4  ENCOUNTER_START,9999,\"Forever boss\",15,20,1\r\n"
    finish = "9/6/2026 12:01:00.000-4  ENCOUNTER_END,9999,\"Forever boss\",15,20,0,60000\r\n"
    file = %{file_path: path, last_parsed_byte: byte_size(committed)}
    File.write!(path, committed <> String.trim_trailing(start))
    assert OpenPull.read(file) == nil
    File.write!(path, committed <> start)
    assert OpenPull.read(file) == %{start_byte: byte_size(committed), name: "Forever boss"}
    File.write!(path, finish, [:append])
    assert OpenPull.read(file) == nil
    assert OpenPull.read(%{file | file_path: path <> ".missing"}) == nil
  end
end
