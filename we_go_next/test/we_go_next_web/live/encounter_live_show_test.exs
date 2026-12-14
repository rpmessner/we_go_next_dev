defmodule WeGoNextWeb.EncounterLiveShowTest do
  use WeGoNextWeb.ConnCase, async: false

  alias WeGoNext.Gold.{
    DimEncounter,
    DimMechanicCriterion,
    DimPlayer,
    EncounterDetail,
    FactFailure
  }

  alias WeGoNext.{Documents, Repo}

  alias WeGoNext.Silver.{
    DamageDone,
    DamageTaken,
    DamageTakenEvent,
    Death,
    DeathDerivation,
    DebuffApplication,
    DefensiveBuffWindow,
    InterruptOpportunity,
    SurvivalAction,
    PlayerInfo
  }

  test "tab clicks patch the URL and survive reload and history", %{conn: conn} do
    write_fixture_document!("tab-history")
    {:ok, view, _} = live(conn, "/encounters/tab-history")

    for tab <- ~w(mechanics damage failures deaths interrupts personal overview) do
      view |> element("button[phx-value-tab=#{tab}]") |> render_click()
      assert_patch(view, "/encounters/tab-history?tab=#{tab}")
      assert has_element?(view, "button[phx-value-tab=#{tab}].border-wow-gold")
    end

    render_patch(view, "/encounters/tab-history?tab=deaths")
    assert has_element?(view, "button[phx-value-tab=deaths].border-wow-gold")
    {:ok, reloaded, _} = live(conn, "/encounters/tab-history?tab=deaths")
    assert has_element?(reloaded, "button[phx-value-tab=deaths].border-wow-gold")
    render_patch(view, "/encounters/tab-history?tab=unknown")
    assert has_element?(view, "button[phx-value-tab=overview].border-wow-gold")
  end

  test "document states use all shared freshness stamps before emptiness", %{conn: conn} do
    write_fixture_document!("current-empty")
    {:ok, _, html} = live(conn, "/encounters/current-empty")
    assert html =~ "Empty Encounter Document"
    refute html =~ "Stale Encounter Document"

    write_fixture_document!("current-populated", %{
      roster: [
        %{
          player_guid: "Player-One",
          player_name: "One",
          class_id: 9,
          spec_id: 266,
          detected_role: "dps",
          item_level: 498
        }
      ]
    })

    {:ok, _, html} = live(conn, "/encounters/current-populated")
    refute html =~ "Empty Encounter Document"
    refute html =~ "Stale Encounter Document"

    # Encounter documents do not consume the Tonight-only boss-health grain.
    for key <-
          Map.keys(WeGoNext.Freshness.current_versions()) --
            [:silver_boss_health_derivation_version],
        value <- [nil, -1, 0] do
      source = "stamp-#{key}-#{inspect(value)}"
      write_fixture_document!(source, %{key => value})
      {:ok, _, html} = live(conn, "/encounters/#{source}")
      assert html =~ "Stale Encounter Document"
      refute html =~ "Empty Encounter Document"
    end

    {:ok, _, html} = live(conn, "/encounters/no-such-document")
    assert html =~ "Encounter Not Found"
  end

  test "mechanics filters toggle both ways and persist across tab patches", %{conn: conn} do
    write_fixture_document!("filters")
    {:ok, view, _} = live(conn, "/encounters/filters?tab=mechanics")

    for event <- ~w(toggle_untagged_mechanics toggle_player_debuffs) do
      selector = "input[phx-click=#{event}]"
      refute has_element?(view, selector <> "[checked]")
      view |> element(selector) |> render_click()
      assert has_element?(view, selector <> "[checked]")
      view |> element("button[phx-value-tab=overview]") |> render_click()
      view |> element("button[phx-value-tab=mechanics]") |> render_click()
      assert has_element?(view, selector <> "[checked]")
      view |> element(selector) |> render_click()
      refute has_element?(view, selector <> "[checked]")
    end
  end

  test "personal player selection persists across tab patches", %{conn: conn} do
    encounter = insert_dim_encounter!()

    for {guid, name} <- [{"Player-One", "One"}, {"Player-Two", "Two"}] do
      insert_player_info!(encounter, %{
        player_guid: guid,
        player_name: name,
        class_id: 9,
        spec_id: 266,
        detected_role: "dps"
      })
    end

    generate_document!(encounter)
    {:ok, view, _} = live(conn, ~p"/encounters/#{encounter.source_encounter_key}?tab=personal")

    view
    |> form("form[phx-change=select_personal_player]", personal: %{player_guid: "Player-One"})
    |> render_change()

    assert has_element?(view, "option[value=Player-One][selected]")

    view
    |> form("form[phx-change=select_personal_player]", personal: %{player_guid: "Player-Two"})
    |> render_change()

    assert has_element?(view, "option[value=Player-Two][selected]")
    view |> element("button[phx-value-tab=overview]") |> render_click()
    view |> element("button[phx-value-tab=personal]") |> render_click()
    assert has_element?(view, "option[value=Player-Two][selected]")
  end

  test "renders an encounter detail page keyed by imported pull id", %{conn: conn} do
    encounter = insert_dim_encounter!()
    player = insert_dim_player!()

    insert_player_info!(encounter, %{
      player_guid: "Player-Tank",
      player_name: "Tankone",
      class_id: 1,
      spec_id: 73,
      item_level: 501,
      detected_role: "tank"
    })

    insert_player_info!(encounter, %{
      player_guid: "Player-One",
      player_name: "One",
      class_id: 9,
      spec_id: 266,
      item_level: 498,
      detected_role: "dps"
    })

    insert_damage_taken!(encounter)
    insert_damage_taken_event!(encounter)
    insert_death!(encounter)
    insert_interrupt_opportunity!(encounter, 1_000, true)
    insert_interrupt_opportunity!(encounter, 2_000, false)
    insert_failure!(encounter, player)
    generate_document!(encounter)

    html =
      conn
      |> get(~p"/encounters/#{encounter.source_encounter_key}")
      |> html_response(200)

    assert html =~ "Plexus Sentinel"
    assert html =~ "Encounter document #{encounter.source_encounter_key}"
    assert html =~ "Started May 01, 2026 08:00 PM"
    assert html =~ "Source Key"
    assert html =~ "Pull Signals"
    assert html =~ "Tracked Failures"
    assert html =~ "Failure Damage"
    assert html =~ "Top Damage Taken"
    assert html =~ "Bad · 1 hit"
    assert html =~ "20 expected"
    assert html =~ ~s(href="/failures")
    assert html =~ "Roster"
    assert html =~ "Tankone"
    assert html =~ "Tank"
    assert html =~ "Warlock"
    assert html =~ "Dps"
    assert html =~ "Demonology"
    assert html =~ "498"
    assert html =~ "Death Recap"
    assert html =~ ~S|<span class="ml-1 text-zinc-500">(1)</span>|
    assert html =~ "Mechanics"
    assert html =~ "Damage"
    assert html =~ "Failures"
    assert html =~ "Interrupt Coverage"
    assert html =~ ~S|<span class="ml-1 text-zinc-500">(2)</span>|
    assert html =~ "Personal Pulls"

    refute html =~ "mechanic_criteria"
  end

  test "renders observed mechanics preview after switching tabs", %{conn: conn} do
    encounter = insert_dim_encounter!()
    player = insert_dim_player!()

    insert_damage_taken_event!(encounter)
    insert_interrupt_opportunity!(encounter, 2_000, false)
    insert_failure!(encounter, player)
    generate_document!(encounter)

    html =
      conn
      |> get(~p"/encounters/#{encounter.source_encounter_key}?tab=mechanics")
      |> html_response(200)

    assert html =~ "Pull Review"
    assert html =~ "Damage Taken"
    assert html =~ "Debuffs"
    assert html =~ "Encounter Spells"
    assert html =~ "Category"
    assert html =~ "Seen As"
    assert html =~ "Bad"
    assert html =~ "Avoidable"
    assert html =~ "1 failure"
    assert html =~ "Spell 101"
    assert html =~ "Show untagged/noise"
    refute html =~ "Damage Done Ranking"
    refute html =~ "Low Damage Warnings"
    refute html =~ "criterion"
    refute html =~ "snapshot"
    refute html =~ "ruleset"
  end

  test "renders damage tab ranking and low damage warnings without early deaths", %{conn: conn} do
    encounter = insert_dim_encounter!()

    insert_player_info!(encounter, %{
      player_guid: "Player-One",
      player_name: "One",
      class_id: 9,
      spec_id: 266,
      detected_role: "dps"
    })

    insert_player_info!(encounter, %{
      player_guid: "Player-Low",
      player_name: "Low",
      class_id: 8,
      spec_id: 62,
      detected_role: "dps"
    })

    insert_player_info!(encounter, %{
      player_guid: "Player-Early",
      player_name: "Early",
      class_id: 4,
      spec_id: 260,
      detected_role: "dps"
    })

    insert_damage_done!(encounter, "Player-One", 501, 900_000)
    insert_damage_done!(encounter, "Player-Low", 501, 120_000)
    insert_damage_done!(encounter, "Player-Early", 501, 10_000)
    insert_death!(encounter, "Player-Early", %{died_at_ms_into_fight: 10_000})

    {:ok, detail} = EncounterDetail.get(encounter.id)

    assert Enum.map(detail.pull_review.low_dps, & &1.player_name) == ["Low"]

    refute Enum.any?(detail.pull_review.low_dps, fn player ->
             player.player_name == "Early"
           end)

    generate_document!(encounter)

    html =
      conn
      |> get(~p"/encounters/#{encounter.source_encounter_key}?tab=damage")
      |> html_response(200)

    assert html =~ "Low Damage Warnings"
    assert html =~ "Damage Done Ranking"
    assert html =~ "Low"
    assert html =~ "400"
    assert html =~ "Early"
    assert html =~ "Early death at 0:10"
    assert html =~ "Survived"
    refute html =~ "Show player-applied debuffs"
    refute html =~ "criterion"
    refute html =~ "source_data"
    refute html =~ "promotion"
  end

  test "Mechanics keeps background damage visible but muted and separates missing evidence", %{
    conn: conn
  } do
    write_fixture_document!("background", %{
      pull_review: %{
        damage_taken_spells: [
          %{
            spell_id: 101,
            spell_name: "Background",
            hits: 4,
            players_hit: 2,
            max_hit: 500,
            total_damage: 900,
            classification: %{
              key: "unavoidable_background",
              actionability: "suppressed",
              label: "Unavoidable / background"
            }
          }
        ]
      },
      observed_mechanics: %{
        missing_evidence: [%{spell_id: 102, spell_name: "Void Fall", evidence_family: "cast"}]
      }
    })

    {:ok, view, _} = live(conn, "/encounters/background?tab=mechanics")
    assert has_element?(view, "tr.text-zinc-400", "Unavoidable / background")
    assert has_element?(view, "tr.text-zinc-400", "900")
    assert has_element?(view, "#missing-evidence", "Void Fall")
  end

  test "keeps damage taken and debuff filters on mechanics tab", %{conn: conn} do
    encounter = insert_dim_encounter!()
    player = insert_dim_player!()

    insert_damage_taken_event!(encounter, %{spell_id: 101, spell_name: "Bad", amount: 100})
    insert_damage_taken_event!(encounter, %{spell_id: 202, spell_name: "Noise", amount: 50})
    insert_debuff_application!(encounter, %{spell_id: 303, source_guid: "Creature-Boss"})
    insert_debuff_application!(encounter, %{spell_id: 404, source_guid: "Player-One"})
    insert_failure!(encounter, player)
    generate_document!(encounter)

    html =
      conn
      |> get(~p"/encounters/#{encounter.source_encounter_key}?tab=mechanics")
      |> html_response(200)

    assert html =~ "Damage Taken"
    assert html =~ "Debuffs"
    assert html =~ "Show player-applied debuffs"
    assert html =~ "Encounter"
    assert html =~ "Bad"
    assert html =~ "Avoidable"
    assert html =~ "Untagged"
    refute html =~ "Damage Done Ranking"
    refute html =~ "Low Damage Warnings"
    refute html =~ "Player applied"
    refute html =~ "criterion"
    refute html =~ "source_data"
    refute html =~ "promotion"
  end

  test "renders failure preview from tracked failures", %{conn: conn} do
    encounter = insert_dim_encounter!()
    player = insert_dim_player!()

    insert_player_info!(encounter, %{
      player_guid: "Player-One",
      player_name: "One",
      class_id: 9,
      spec_id: 266,
      detected_role: "dps"
    })

    insert_failure!(encounter, player)
    generate_document!(encounter)

    html =
      conn
      |> get(~p"/encounters/#{encounter.source_encounter_key}?tab=failures")
      |> html_response(200)

    assert html =~ "Failures"
    assert html =~ "Bad"
    assert html =~ "Spell 101"
    assert html =~ "One"
    assert html =~ "1"
    assert html =~ "100 damage"
    refute html =~ "No mechanic failures exist"
  end

  test "renders player encounter performance history on personal tab", %{conn: conn} do
    previous =
      insert_dim_encounter!(%{
        start_time: ~U[2026-05-01 19:50:00Z],
        success: false,
        fight_time_ms: 240_000
      })

    current =
      insert_dim_encounter!(%{
        start_time: ~U[2026-05-01 20:00:00Z],
        success: true,
        fight_time_ms: 300_000
      })

    player = insert_dim_player!()

    for encounter <- [previous, current] do
      insert_player_info!(encounter, %{
        player_guid: "Player-One",
        player_name: "One",
        class_id: 9,
        spec_id: 266,
        detected_role: "dps"
      })

      insert_damage_taken!(encounter)
      insert_failure!(encounter, player)
    end

    insert_damage_taken_event!(current)
    insert_defensive_window!(current)
    insert_death!(previous)
    generate_document!(current)

    html =
      conn
      |> get(~p"/encounters/#{current.source_encounter_key}?tab=personal")
      |> html_response(200)

    assert html =~ "Personal Pulls"
    assert html =~ "Plexus Sentinel"
    assert html =~ current.source_encounter_key
  end

  test "renders not found state for missing pull id", %{conn: conn} do
    html =
      conn
      |> get(~p"/encounters/999999")
      |> html_response(200)

    assert html =~ "Encounter Not Found"
    assert html =~ "No encounter document exists for source key 999999"
  end

  test "renders encounter detail from a fixture document without read-model rows", %{conn: conn} do
    write_fixture_document!("fixture-source-key", %{
      roster: [
        %{
          player_guid: "Player-Fixture",
          player_name: "Fixtureplayer",
          class_id: 9,
          spec_id: 266,
          detected_role: "dps",
          item_level: 515
        }
      ],
      counts: %{players: 1, deaths: 0, interrupt_opportunities: 0},
      observed_mechanics: %{
        counts: %{observed_spells: 1},
        mechanics: [
          %{
            spell_id: 101,
            spell_name: "Fixture Blast",
            boss_name: "Fixture Boss",
            observed: %{total_damage: 100, damage_hits: 1, debuff_applications: 0},
            facts: %{failure_count: 0},
            operator: %{catalog: nil, criteria: [], rule_status: "untracked", diagnostics: []}
          }
        ]
      }
    })

    html =
      conn
      |> get(~p"/encounters/fixture-source-key")
      |> html_response(200)

    assert html =~ "Fixture Boss"
    assert html =~ "Encounter document fixture-source-key"
    assert html =~ "Fixtureplayer"
    assert html =~ "Mechanics"
    refute html =~ "Encounter Not Found"
  end

  test "explains empty fixture documents", %{conn: conn} do
    write_fixture_document!("empty-source-key")

    html =
      conn
      |> get(~p"/encounters/empty-source-key")
      |> html_response(200)

    assert html =~ "Empty Encounter Document"
    assert html =~ "no roster, deaths, failures, damage review rows"
    assert html =~ "No player roster data exists for this pull yet."
  end

  test "schema 2 with current derivations remains readable but stale on Mechanics", %{conn: conn} do
    write_fixture_document!("old-mechanics", %{
      schema_version: 2,
      pull_review: %{
        damage_taken_spells: [
          %{
            spell_id: 101,
            spell_name: "Blast",
            hits: 1,
            players_hit: 1,
            max_hit: 100,
            total_damage: 100
          }
        ]
      },
      observed_mechanics: %{
        counts: %{observed_spells: 1},
        mechanics: [
          %{
            spell_id: 101,
            spell_name: "Blast",
            boss_name: "Fixture Boss",
            observed: %{
              total_damage: 100,
              damage_hits: 1,
              debuff_applications: 0,
              interrupt_opportunities: 0,
              affected_players: 1,
              debuffed_players: 0,
              interrupt_target_count: 0
            },
            facts: %{failure_count: 0},
            classification: %{key: "avoidable", label: "Avoidable", actionability: "actionable"},
            operator: %{catalog: %{mechanic_type: "avoidable"}}
          }
        ]
      }
    })

    {:ok, document} = Documents.fetch_encounter("old-mechanics")
    {:ok, view, html} = live(conn, "/encounters/old-mechanics?tab=mechanics")
    assert has_element?(view, "#damage-spell-101", "Avoidable")
    assert html =~ "Stale Encounter Document"
    assert html =~ "Rebuild the encounter document"
    assert Documents.stale?(document)
  end

  test "reports an unstamped death projection as stale", %{conn: conn} do
    write_fixture_document!("unstamped-deaths", %{silver_death_derivation_version: nil})
    {:ok, _view, html} = live(conn, "/encounters/unstamped-deaths")
    assert html =~ "Stale Encounter Document"
    assert html =~ "Force reimport the source log"
  end

  test "reports a version 2 fixture document as stale", %{conn: conn} do
    write_fixture_document!("stale-source-key", %{
      derivation_version: 2,
      roster: [
        %{
          player_guid: "Player-Stale",
          player_name: "Staleplayer",
          class_id: 1,
          spec_id: 71,
          detected_role: "dps",
          item_level: nil
        }
      ],
      counts: %{players: 1, deaths: 0, interrupt_opportunities: 0}
    })

    html =
      conn
      |> get(~p"/encounters/stale-source-key")
      |> html_response(200)

    assert html =~ "Stale Encounter Document"
    assert html =~ ~r/generated with derivation version\s*<span class="font-mono">2<\/span>/

    assert html =~
             ~r/app expects\s*<span class="font-mono">#{Documents.current_derivation_version()}<\/span>/
  end

  test "local encounter detail has no upload controls or public report link", %{conn: conn} do
    write_fixture_document!("local-source-key")

    html = conn |> get(~p"/encounters/local-source-key") |> html_response(200)

    assert html =~ "Encounter document local-source-key"
    refute html =~ "Public Upload"
    refute html =~ "Upload"
    refute html =~ "enqueue_upload"
    refute html =~ "View public report"
  end

  test "renders the death survival strip and toggles heal rows", %{conn: conn} do
    encounter = insert_dim_encounter!()

    # Frost mage: Ice Block and Ice Barrier talented, Alter Time untalented.
    insert_player_info!(encounter, %{
      player_guid: "Player-One",
      player_name: "One",
      class_id: 8,
      spec_id: 64,
      detected_role: "dps",
      talents: [
        %{"node_id" => 62_100, "entry_id" => 80_181, "rank" => 1},
        %{"node_id" => 62_101, "entry_id" => 80_176, "rank" => 1}
      ]
    })

    insert_player_info!(encounter, %{
      player_guid: "Player-Two",
      player_name: "Quiet",
      class_id: 8,
      spec_id: 63,
      detected_role: "dps"
    })

    # Ice Barrier still active when the player dies -> died through.
    %DefensiveBuffWindow{}
    |> DefensiveBuffWindow.changeset(%{
      encounter_dim_id: encounter.id,
      target_guid: "Player-One",
      source_guid: "Player-One",
      spell_id: 11_426,
      spell_name: "Ice Barrier",
      category: "personal",
      started_at_ms_into_fight: 66_000
    })
    |> Repo.insert!()

    insert_survival_action!(encounter, %{
      spell_id: 11_426,
      spell_name: "Ice Barrier",
      kind: "defensive",
      category: "personal",
      used_at_ms_into_fight: 66_000
    })

    # Healthstone 50s before death: inside its 60s cooldown at death.
    insert_survival_action!(encounter, %{used_at_ms_into_fight: 20_000})

    insert_death!(encounter, "Player-One", %{
      died_at_ms_into_fight: 70_000,
      window_ms: 10_000,
      window_truncated: false,
      window_events: [
        %{
          "kind" => "damage",
          "ms_into_fight" => 68_000,
          "spell_id" => 101,
          "spell_name" => "Bad",
          "source_guid" => "Creature-One",
          "source_name" => "Creature One",
          "amount" => 90_000,
          "overkill" => 0,
          "school" => 4,
          "timestamp" => "fixture"
        },
        %{
          "kind" => "heal",
          "ms_into_fight" => 68_500,
          "spell_id" => 139,
          "spell_name" => "Renew",
          "source_guid" => "Player-Healer",
          "source_name" => "Healer",
          "amount" => 12_000,
          "overheal" => 2_000
        },
        %{
          "kind" => "survival_action",
          "ms_into_fight" => 66_000,
          "spell_id" => 11_426,
          "spell_name" => "Ice Barrier",
          "caster_guid" => "Player-One",
          "action_kind" => "defensive",
          "category" => "personal",
          "heal_amount" => nil,
          "overheal_amount" => nil
        }
      ]
    })

    generate_document!(encounter)

    {:ok, view, _html} =
      live(conn, ~p"/encounters/#{encounter.source_encounter_key}?tab=deaths")

    html = render(view)

    assert html =~ "died through"
    assert html =~ "Ice Barrier"
    assert html =~ "available, unused"
    assert html =~ "on cooldown (inferred)"
    assert html =~ "Untalented"
    assert html =~ "Alter Time"
    assert html =~ "Never rocked or potted:"
    assert html =~ "Quiet"
    assert html =~ "Cooldown and availability are inferred"
    assert html =~ "Events in the final 10s before death."

    # Heal rows stay behind the default-off checkbox.
    refute html =~ "Renew"
    assert html =~ "Show 1 heal row"

    html = view |> element("input[phx-click=toggle_death_heals]") |> render_click()
    assert html =~ "Renew"
    assert html =~ "Heals received in window"
    html = view |> element("input[phx-click=toggle_death_heals]") |> render_click()
    refute html =~ "Renew"
  end

  test "death cards degrade when the document predates survival analysis", %{conn: conn} do
    key = "legacy-doc-#{System.unique_integer([:positive])}"

    write_fixture_document!(key, %{
      counts: %{players: 0, deaths: 1, interrupt_opportunities: 0, operator: %{}},
      deaths: [
        %{
          target_guid: "Player-One",
          player_name: "One",
          class_id: 8,
          spec_id: 64,
          detected_role: "dps",
          died_at_ms_into_fight: 10_000,
          killing_blow_spell_id: 101,
          killing_blow_source_guid: "Creature-One",
          damage_recap: [
            %{
              "ms_into_fight" => 10_000,
              "spell_id" => 101,
              "spell_name" => "Bad",
              "source_guid" => "Creature-One",
              "source_name" => "Creature One",
              "amount" => 100,
              "overkill" => 10
            }
          ],
          operator: %{id: 1}
        }
      ]
    })

    html =
      conn
      |> get(~p"/encounters/#{key}?tab=deaths")
      |> html_response(200)

    assert html =~ "No survival analysis in this document"
    assert html =~ "Bad"
    assert html =~ "Events in the final 10s before death."
  end

  defp insert_dim_encounter!(attrs \\ %{}) do
    source_start_byte = System.unique_integer([:positive])

    %DimEncounter{}
    |> DimEncounter.changeset(
      Map.merge(
        %{
          source_head_sha256: String.duplicate("a", 64),
          source_encounter_key: "source-key-#{System.unique_integer([:positive])}",
          wow_encounter_id: "2887",
          name: "Plexus Sentinel",
          difficulty_id: 16,
          difficulty_name: "Mythic",
          group_size: 20,
          instance_id: "2652",
          start_time: ~U[2026-05-01 20:00:00Z],
          end_time: ~U[2026-05-01 20:05:00Z],
          success: false,
          fight_time_ms: 300_000,
          start_byte: source_start_byte,
          end_byte: source_start_byte + 1_000
        },
        attrs
      )
    )
    |> Repo.insert!()
  end

  defp insert_dim_player! do
    %DimPlayer{}
    |> DimPlayer.changeset(%{
      player_guid: "Player-One",
      player_name: "One"
    })
    |> Repo.insert!()
  end

  defp insert_player_info!(%DimEncounter{} = encounter, attrs) do
    attrs =
      Map.merge(
        %{
          encounter_dim_id: encounter.id,
          detected_role: "unknown"
        },
        attrs
      )

    %PlayerInfo{}
    |> PlayerInfo.changeset(attrs)
    |> Repo.insert!()
  end

  defp insert_damage_taken!(%DimEncounter{} = encounter) do
    %DamageTaken{}
    |> DamageTaken.changeset(%{
      encounter_dim_id: encounter.id,
      target_guid: "Player-One",
      source_guid: "Creature-One",
      spell_id: 101,
      total_amount: 100,
      hit_count: 1,
      max_hit: 100,
      overkill_total: 0,
      source_is_npc: true
    })
    |> Repo.insert!()
  end

  defp insert_damage_done!(%DimEncounter{} = encounter, source_guid, spell_id, total_amount) do
    %DamageDone{}
    |> DamageDone.changeset(%{
      encounter_dim_id: encounter.id,
      source_guid: source_guid,
      target_guid: "Creature-Boss",
      spell_id: spell_id,
      total_amount: total_amount,
      hit_count: 3,
      max_hit: div(total_amount, 3)
    })
    |> Repo.insert!()
  end

  defp insert_damage_taken_event!(%DimEncounter{} = encounter, attrs \\ %{}) do
    attrs =
      Map.merge(
        %{
          encounter_dim_id: encounter.id,
          combat_log_event_index: System.unique_integer([:positive]),
          event_type: "SPELL_DAMAGE",
          occurred_at_ms_into_fight: 1_000,
          target_guid: "Player-One",
          target_name: "One",
          source_guid: "Creature-One",
          source_name: "Creature One",
          source_is_npc: true,
          spell_id: 101,
          spell_name: "Bad",
          amount: 100,
          overkill: 0
        },
        attrs
      )

    %DamageTakenEvent{}
    |> DamageTakenEvent.changeset(attrs)
    |> Repo.insert!()
  end

  defp insert_survival_action!(%DimEncounter{} = encounter, attrs) do
    attrs =
      Map.merge(
        %{
          encounter_dim_id: encounter.id,
          caster_guid: "Player-One",
          target_guid: "Player-One",
          spell_id: 6262,
          spell_name: "Healthstone",
          kind: "healthstone",
          category: "consumable",
          used_at_ms_into_fight: 1_000
        },
        attrs
      )

    %SurvivalAction{}
    |> SurvivalAction.changeset(attrs)
    |> Repo.insert!()
  end

  defp insert_death!(%DimEncounter{} = encounter) do
    insert_death!(encounter, "Player-One")
  end

  defp insert_death!(%DimEncounter{} = encounter, target_guid, attrs \\ %{}) do
    %Death{}
    |> Death.changeset(
      Map.merge(
        %{
          encounter_dim_id: encounter.id,
          target_guid: target_guid,
          died_at_ms_into_fight: 10_000,
          killing_blow_spell_id: 101,
          killing_blow_source_guid: "Creature-One",
          damage_recap: [
            %{
              "ms_into_fight" => 10_000,
              "spell_id" => 101,
              "spell_name" => "Bad",
              "source_guid" => "Creature-One",
              "source_name" => "Creature One",
              "amount" => 100,
              "overkill" => 10
            }
          ]
        },
        attrs
      )
    )
    |> Repo.insert!()
  end

  defp insert_debuff_application!(%DimEncounter{} = encounter, attrs) do
    attrs =
      Map.merge(
        %{
          encounter_dim_id: encounter.id,
          target_guid: "Player-One",
          source_guid: "Creature-One",
          spell_id: 303,
          applied_at_ms_into_fight: 1_000,
          stack_count: 1
        },
        attrs
      )

    %DebuffApplication{}
    |> DebuffApplication.changeset(attrs)
    |> Repo.insert!()
  end

  defp insert_defensive_window!(%DimEncounter{} = encounter) do
    %DefensiveBuffWindow{}
    |> DefensiveBuffWindow.changeset(%{
      encounter_dim_id: encounter.id,
      target_guid: "Player-One",
      source_guid: "Player-One",
      spell_id: 104_773,
      spell_name: "Unending Resolve",
      category: "personal",
      started_at_ms_into_fight: 500,
      ended_at_ms_into_fight: 1_500,
      duration_ms: 1_000
    })
    |> Repo.insert!()
  end

  defp insert_interrupt_opportunity!(%DimEncounter{} = encounter, time_ms, success) do
    %InterruptOpportunity{}
    |> InterruptOpportunity.changeset(%{
      encounter_dim_id: encounter.id,
      target_npc_guid: "Creature-Caster",
      interrupted_spell_id: 1_249_017,
      opportunity_ms_into_fight: time_ms,
      success: success,
      interrupter_guid: if(success, do: "Player-One"),
      interrupting_spell_id: if(success, do: 1766)
    })
    |> Repo.insert!()
  end

  defp insert_failure!(%DimEncounter{} = encounter, %DimPlayer{} = player) do
    criterion = get_or_insert_failure_criterion!()

    %FactFailure{}
    |> FactFailure.changeset(%{
      encounter_dim_id: encounter.id,
      player_dim_id: player.id,
      criterion_dim_id: criterion.id,
      product: criterion.product,
      channel: criterion.channel,
      build_version: criterion.build_version,
      build_key: criterion.build_key,
      failure_count: 1,
      total_damage: 100
    })
    |> Repo.insert!()
  end

  defp get_or_insert_failure_criterion! do
    Repo.get_by(DimMechanicCriterion, spell_id: 101, mechanic_type: "avoidable") ||
      %DimMechanicCriterion{}
      |> DimMechanicCriterion.changeset(%{
        spell_id: 101,
        spell_name: "Bad",
        mechanic_type: "avoidable",
        threshold: %{"max_hits" => 0}
      })
      |> Repo.insert!()
  end

  defp generate_document!(%DimEncounter{} = encounter) do
    assert {:ok, _result} = Documents.generate_for_encounter(encounter.id)
  end

  defp write_fixture_document!(source_encounter_key, overrides \\ %{}) do
    document =
      %{
        schema_version: WeGoNext.Documents.EncounterDocument.schema_version(),
        generated_at: "2026-07-08T20:10:00Z",
        derivation_version: Documents.current_derivation_version(),
        silver_interrupt_derivation_version:
          WeGoNext.Silver.InterruptOpportunity.current_version(),
        silver_death_derivation_version: DeathDerivation.current_version(),
        failure_derivation_version: Documents.current_derivation_version(),
        wipe_cause_derivation_version: WeGoNext.Gold.FactWipeCause.current_version(),
        source_encounter_key: source_encounter_key,
        encounter: %{
          id: 9_001,
          source_encounter_key: source_encounter_key,
          wow_encounter_id: "fixture-boss",
          name: "Fixture Boss",
          difficulty_id: 16,
          difficulty_name: "Mythic",
          group_size: 20,
          instance_id: "fixture-instance",
          start_time: "2026-07-08T20:00:00Z",
          end_time: "2026-07-08T20:05:00Z",
          success: false,
          fight_time_ms: 300_000,
          operator: %{}
        },
        counts: %{players: 0, deaths: 0, interrupt_opportunities: 0, operator: %{}},
        roster: [],
        deaths: [],
        pull_review: %{
          damage_done: [],
          low_dps: [],
          damage_taken_spells: [],
          debuffs: %{all: [], boss: [], player: []}
        },
        failure_preview: %{
          counts: %{mechanics: 0, players: 0, failures: 0, damage: 0},
          mechanics: [],
          operator: %{diagnostics: []}
        },
        interrupt_coverage: %{spell_coverage: [], player_contributions: []},
        personal_pull_summary: %{
          selected_player_guid: nil,
          players: [],
          operator: %{selected_player_guid: nil}
        },
        observed_mechanics: %{counts: %{observed_spells: 0, operator: %{}}, mechanics: []}
      }
      |> deep_merge(overrides)

    path =
      Path.join([
        Application.fetch_env!(:we_go_next, :documents_root),
        "encounters",
        "#{source_encounter_key}.json"
      ])

    File.mkdir_p!(Path.dirname(path))
    File.write!(path, Jason.encode!(document))
  end

  defp deep_merge(map, overrides) do
    Map.merge(map, overrides, fn _key, left, right ->
      if is_map(left) and is_map(right), do: deep_merge(left, right), else: right
    end)
  end
end
