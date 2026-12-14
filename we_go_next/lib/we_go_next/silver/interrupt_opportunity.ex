defmodule WeGoNext.Silver.InterruptOpportunity do
  @moduledoc """
  One observed kick or watched completion. Only matched windows have start evidence;
  a completion alone is not a miss.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias WeGoNext.Gold.DimEncounter

  def current_version, do: 2

  @schema_prefix "silver"

  schema "interrupt_opportunity" do
    field(:target_npc_guid, :string)
    field(:interrupted_spell_id, :integer)
    field(:opportunity_ms_into_fight, :integer)
    field(:cast_started_ms, :integer)
    field(:success, :boolean)
    field(:interrupter_guid, :string)
    field(:interrupting_spell_id, :integer)

    belongs_to(:encounter, DimEncounter, foreign_key: :encounter_dim_id)

    timestamps(updated_at: false, type: :utc_datetime_usec)
  end

  @doc false
  def changeset(interrupt_opportunity, attrs) do
    interrupt_opportunity
    |> cast(attrs, [
      :encounter_dim_id,
      :target_npc_guid,
      :interrupted_spell_id,
      :opportunity_ms_into_fight,
      :success,
      :cast_started_ms,
      :interrupter_guid,
      :interrupting_spell_id
    ])
    |> validate_required([
      :encounter_dim_id,
      :target_npc_guid,
      :interrupted_spell_id,
      :opportunity_ms_into_fight,
      :success
    ])
    |> unique_constraint(
      [:encounter_dim_id, :target_npc_guid, :interrupted_spell_id, :opportunity_ms_into_fight],
      name: :silver_interrupt_opportunity_natural_key
    )
  end
end
