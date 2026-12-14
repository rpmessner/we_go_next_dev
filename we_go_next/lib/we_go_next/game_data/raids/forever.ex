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
      # Ragefire Chasm log, 2026-12-13. PROJECT_ID is a log header field;
      # the kit snapshot above supplies client_project and the full build number.
      current_build: "1.60.1",
      release_channel: nil,
      combat_log_version: 22,
      combat_log_project_id: 18,
      zone_ids: [389],
      dbm_module_map_ids: []
    }
  end

  def bosses, do: []
  def mechanics, do: []
  def rule_criteria, do: []
end
