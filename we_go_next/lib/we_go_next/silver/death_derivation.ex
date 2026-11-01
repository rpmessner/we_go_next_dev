defmodule WeGoNext.Silver.DeathDerivation do
  @moduledoc """
  Version of the death projection, stamped per encounter (including zero deaths).

  Version 1 was unstamped and included Feign Death. Version 2 excludes
  unconscious UNIT_DIED events. Version 3 selects the newest non-self
  overkill hit, falling back to newest non-self damage, then newest damage.
  Only a bronze-to-silver projection may stamp
  this version; gold/document rebuilds cannot repair stale silver.
  """

  @current_version 3

  def current_version, do: @current_version
end
