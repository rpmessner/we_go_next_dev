defmodule WeGoNext.KillingBlow do
  @moduledoc "Shared killing-blow selection over newest-first damage recaps."

  @doc """
  Selects the newest positive-overkill hit not sourced by the dying player;
  otherwise the newest hit not sourced by them; otherwise the newest hit (or nil
  for an empty recap). Overkill alone does not mark the moment of death: on
  12.x logs a player can take several positive-overkill hits seconds apart
  while still alive, and self-ticks such as Fel Armor carry overkill larger
  than their damage. Recap order preserves log order, including timestamp ties.
  Returns the original row, accepting silver string keys or normalized atom keys.
  """
  def select(recap, player_guid) do
    external = Enum.filter(recap, &(value(&1, :source_guid) != player_guid))
    Enum.find(external, &lethal?/1) || List.first(external) || List.first(recap)
  end

  defp lethal?(hit) do
    overkill = value(hit, :overkill)
    is_number(overkill) and overkill > 0
  end

  defp value(hit, key), do: Map.get(hit, key, Map.get(hit, Atom.to_string(key)))
end
