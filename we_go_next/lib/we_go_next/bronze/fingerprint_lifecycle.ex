defmodule WeGoNext.Bronze.FingerprintLifecycle do
  @moduledoc "Pure fingerprint policy. FileFingerprint and CombatLogReconciler run the IO effects."
  use WeGoNext.StateTable

  @states ~w(empty provisional stable legacy)a
  @events ~w(refresh archive)a
  @guards ~w(always unread full nonempty)a
  @effects ~w(read_head store weak_match compare_prefix compare_head)a
  @rows (for state <- [:empty, :provisional] do
           [
             {state, :refresh, :unread, state, [:read_head]},
             {state, :refresh, :full, :stable, [:store]},
             {state, :refresh, :nonempty, :provisional, [:store]},
             {state, :refresh, :always, :empty, [:store]}
           ]
         end)
        |> List.flatten()
  @rows @rows ++
          [
            {:stable, :refresh, :always, :stable, []},
            {:legacy, :refresh, :always, :legacy, []},
            {:empty, :archive, :always, :empty, [:weak_match]},
            {:provisional, :archive, :always, :provisional, [:compare_prefix]},
            {:stable, :archive, :always, :stable, [:compare_head]},
            {:legacy, :archive, :always, :legacy, [:compare_head]}
          ]

  @empty_sha256 Base.encode16(:crypto.hash(:sha256, ""), case: :lower)
  def state(%{head_sha256: hash}) when hash in [nil, @empty_sha256], do: :empty
  def state(%{head_bytes: bytes}) when bytes in 1..4095, do: :provisional
  def state(%{head_bytes: 4096}), do: :stable
  def state(_), do: :legacy

  def step(state, event, ctx),
    do: WeGoNext.StateTable.step(@rows, state, event, ctx, &guard/2, &reduce/2)

  defp guard(:always, _), do: true
  defp guard(:unread, ctx), do: is_nil(ctx.head_bytes)
  defp guard(:full, ctx), do: ctx.head_bytes == 4096
  defp guard(:nonempty, ctx), do: ctx.head_bytes > 0
  defp reduce(:store, ctx), do: ctx
  defp reduce(_, ctx), do: ctx
end
