defmodule WeGoNext.Bronze.FingerprintLifecycleTest do
  use ExUnit.Case, async: true
  alias WeGoNext.Bronze.FingerprintLifecycle, as: Machine

  test "TLC rules hold after every prefix of random observation/archive sequences" do
    :rand.seed(:exsss, {43, 18, 701})

    for initial <- Machine.states(), _ <- 1..200 do
      Enum.reduce(1..100, initial, fn _, state ->
        bytes = Enum.random([0, 1, 100, 4095, 4096])
        event = Enum.random(Machine.events())
        ctx = %{head_bytes: bytes}
        {:ok, next, ^ctx, effects} = Machine.step(state, event, ctx)
        if state == :stable, do: assert(next == :stable, "StableFrozen")
        if state == :legacy, do: assert(next == :legacy, "LegacyNoGuessedLength")

        if event == :archive do
          assert next == state
          assert :weak_match in effects == (state == :empty), "WeakOnlyEmpty"
          assert :compare_prefix in effects == (state == :provisional), "ExactPrefix"
          assert :compare_head in effects == state in [:stable, :legacy], "FullHeadRequired"
        else
          if state in [:empty, :provisional] do
            expected =
              cond do
                bytes == 4096 -> :stable
                bytes > 0 -> :provisional
                true -> :empty
              end

            assert next == expected, "RefreshClassifies"
            assert effects == [:store]
          else
            assert effects == []
          end
        end

        next
      end)
    end
  end

  test "the adapter reads only provisional evidence before submitting the sampled bytes" do
    for state <- Machine.states() do
      expected = if state in [:empty, :provisional], do: [:read_head], else: []

      assert {:ok, ^state, %{head_bytes: nil}, ^expected} =
               Machine.step(state, :refresh, %{head_bytes: nil})
    end
  end

  test "persisted state restores without guessing the sample length from file size" do
    empty = Base.encode16(:crypto.hash(:sha256, ""), case: :lower)
    assert Machine.state(%{head_sha256: nil}) == :empty
    assert Machine.state(%{head_sha256: empty, file_size: 999_999}) == :empty
    assert Machine.state(%{head_sha256: "hash", head_bytes: nil, file_size: 9}) == :legacy
    assert Machine.state(%{head_sha256: "hash", head_bytes: 10}) == :provisional
    assert Machine.state(%{head_sha256: "hash", head_bytes: 4096}) == :stable
  end

  test "table artifacts match and all states are reachable from fresh/legacy restoration" do
    root = Path.expand("../../../../docs/state-machines/fingerprint", __DIR__)
    assert File.read!(Path.join(root, "implementation-matrix.md")) == Machine.matrix()
    assert File.read!(Path.join(root, "implementation.mmd")) == Machine.diagram()

    reachable =
      Enum.reduce(1..4, MapSet.new([:empty, :legacy]), fn _, known ->
        Enum.reduce(Machine.rows(), known, fn {from, _, _, to, _}, acc ->
          if MapSet.member?(known, from), do: MapSet.put(acc, to), else: acc
        end)
      end)

    assert reachable == MapSet.new(Machine.states())
    assert Machine.step(:empty, :unknown, %{}) == :invalid
  end
end
