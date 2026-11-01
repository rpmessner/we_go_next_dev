defmodule WeGoNext.Silver.BossHealth do
  @moduledoc """
  Pull/unit-grain last observed health. Version 1 selects hostile NPCs whose
  maximum observed HP is at least half the pull's largest observed maximum.
  Only bronze-to-silver projection stamps this version, including empty pulls.
  """
  use Ecto.Schema

  @schema_prefix "silver"
  schema "boss_health" do
    field(:encounter_dim_id, :integer)
    field(:unit_guid, :string)
    field(:unit_name, :string)
    field(:max_hp, :integer)
    field(:last_hp, :integer)
    field(:last_observed_ms, :integer)
    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  def current_version, do: 1

  def remaining(_rows, true), do: 0.0
  def remaining([], _success), do: nil

  def remaining(rows, _success),
    do: Enum.sum(Enum.map(rows, & &1.last_hp)) / Enum.sum(Enum.map(rows, & &1.max_hp)) * 100
end
