defmodule WeGoNext.Bronze.LogPathTest do
  use ExUnit.Case, async: true

  alias WeGoNext.Bronze.LogPath
  alias WeGoNext.CombatLogFile

  @moduletag :tmp_dir
  setup %{tmp_dir: dir} do
    name = "WoWCombatLog-112725_120000.txt"
    live = Path.join(dir, name)
    archive = Path.join([dir, "warcraftlogsarchive", "Archive-" <> name])
    File.mkdir_p!(Path.dirname(archive))
    File.write!(live, "sample")
    {:ok, row} = CombatLogFile.attrs_from_file(live, 1)
    File.rm!(live)
    %{row: %{row | file_path: "/old/" <> name}, live: live, archive: archive}
  end

  test "missing and incorrect files are distinct, even at the recorded size", ctx do
    assert LogPath.resolve(ctx.row, ctx.tmp_dir) == {:error, :missing}
    File.write!(ctx.archive, "wrong!")
    assert LogPath.resolve(ctx.row, ctx.tmp_dir) == {:error, :identity_mismatch}
    legacy = %{ctx.row | head_sha256: nil, head_bytes: nil}
    assert LogPath.resolve(legacy, ctx.tmp_dir) == {:ok, ctx.archive}
    File.write!(ctx.archive, "wrong size")
    assert LogPath.resolve(legacy, ctx.tmp_dir) == {:error, :identity_mismatch}
  end

  test "a matching head cannot replace bytes already imported", ctx do
    File.write!(ctx.archive, "sample")
    row = %{ctx.row | last_parsed_byte: 50}
    assert LogPath.resolve(row, ctx.tmp_dir) == {:error, :identity_mismatch}
  end

  test "matching live and archive copies are ambiguous", ctx do
    File.write!(ctx.live, "sample")
    File.cp!(ctx.live, ctx.archive)
    assert LogPath.resolve(ctx.row, ctx.tmp_dir) == {:error, :ambiguous}
  end

  test "an archived log can grow beyond its saved prefix", ctx do
    File.write!(ctx.archive, "sample plus more")
    assert LogPath.resolve(ctx.row, ctx.tmp_dir) == {:ok, ctx.archive}
  end
end
