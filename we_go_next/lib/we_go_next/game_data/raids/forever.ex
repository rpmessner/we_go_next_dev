defmodule WeGoNext.GameData.Raids.Forever do
  @moduledoc """
  WoW Forever product grouping for mechanics confirmed through log discovery.

  Starts empty: no boss, encounter, or spell IDs are inferred from Retail.
  """

  def info do
    %{
      name: "WoW Forever",
      slug: "forever",
      product: "wow",
      channel: "forever",
      client_project: "WOW_PROJECT_MAINLINE",
      interface: 16_001,
      build_line: "1.60.x",
      last_observed_build: "1.60.1.69893",
      product_folder: "_forever_",
      restrictions: "Midnight",
      # Kit snapshot: 2026-09-18 (then beta in _classic_beta_). The operator
      # confirms _forever_ now. Current build, release channel and file-log
      # format remain unknown until Thursday's we-g3h probe; channel above
      # identifies the catalog, not a claim about beta/live release status.
      current_build: nil,
      release_channel: nil,
      combat_log_version: nil,
      zone_ids: [],
      dbm_module_map_ids: []
    }
  end

  def bosses, do: []
  def mechanics, do: []
  def rule_criteria, do: []
end
