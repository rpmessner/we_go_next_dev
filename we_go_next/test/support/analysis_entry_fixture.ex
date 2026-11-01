defmodule WeGoNext.AnalysisEntryFixture do
  @moduledoc false
  alias WeGoNext.{Accounts, Analysis, CombatLogFile, Documents, Repo}
  alias WeGoNext.Gold.{DimEncounter, DimMechanicCriterion, DimPlayer, FactFailure}

  def create do
    log =
      Repo.insert!(%CombatLogFile{
        user_id: Accounts.get_or_create_default_user().id,
        file_path: "/entry-#{System.unique_integer([:positive])}.txt",
        last_parsed_at: ~U[2026-09-06 23:00:00Z]
      })

    dim =
      Repo.insert!(%DimEncounter{
        source_file_path: log.file_path,
        source_encounter_key: "entry-#{log.id}",
        wow_encounter_id: "3176",
        name: "The Twin Fangs",
        start_time: ~U[2026-09-06 23:00:00.000000Z],
        start_byte: 0,
        end_byte: 100,
        fight_time_ms: 180_000,
        success: false,
        difficulty_id: 15
      })

    pull =
      Repo.insert!(%WeGoNext.Encounters.Encounter{
        combat_log_file_id: log.id,
        name: dim.name,
        wow_encounter_id: dim.wow_encounter_id,
        start_time: dim.start_time,
        start_byte: 0,
        end_byte: 100,
        fight_time_ms: dim.fight_time_ms,
        success: false,
        difficulty_id: 15
      })

    criterion =
      Repo.insert!(%DimMechanicCriterion{
        criterion_key: "entry-#{log.id}",
        spell_id: 12_345,
        spell_name: "Eternal Venom",
        boss_name: dim.name,
        mechanic_type: "avoidable",
        threshold: %{},
        active: true
      })

    player = Repo.insert!(%DimPlayer{player_guid: "Player-entry-#{log.id}", player_name: "Kahnu"})

    Repo.insert!(%FactFailure{
      encounter_dim_id: dim.id,
      player_dim_id: player.id,
      criterion_dim_id: criterion.id,
      failure_count: 2,
      total_damage: 1000
    })

    {:ok, _} = Documents.generate_for_encounter(dim.id)
    %{log: log, dim: dim, pull: pull}
  end

  def question(fixture, state \\ "answered") do
    {:ok, session} = Analysis.start_session(%{"log" => to_string(fixture.log.id)})

    scope =
      Enum.find(Analysis.Page.scopes(fixture.log, []), &(&1.key == "pull:#{fixture.pull.id}")).scope

    Repo.insert!(%Analysis.Question{
      session_id: session.id,
      scope: scope,
      text: "Why did this pull wipe?",
      model: session.model,
      state: state,
      answer:
        if(state == "answered",
          do: "Check Eternal Venom positioning before the next pull [inference]."
        ),
      error: if(state == "failed", do: "Offline model unavailable")
    })
  end
end
