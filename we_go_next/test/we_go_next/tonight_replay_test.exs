defmodule WeGoNext.TonightReplayTest do
  use WeGoNext.DataCase, async: false
  alias WeGoNext.{Accounts, Importer, Tonight}

  test "a real document-write failure leaves an error card after remount" do
    Ecto.Adapters.SQL.Sandbox.mode(WeGoNext.Repo, {:shared, self()})
    previous = Application.fetch_env!(:we_go_next, :documents_root)
    root = Path.join(System.tmp_dir!(), "tonight-failure-#{System.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(root, "index.json"))
    Application.put_env(:we_go_next, :documents_root, root)

    on_exit(fn ->
      Application.put_env(:we_go_next, :documents_root, previous)
      File.rm_rf!(root)
    end)

    user = Accounts.get_or_create_default_user()
    fixture = Path.expand("../fixtures/combat_log_base.txt", __DIR__)
    assert {:ok, result} = Importer.import_log(fixture, user.id)
    assert [{:error, :eisdir}] = result.medallion_results
    assert [%{phase: :failed, error: ":eisdir"}] = Tonight.load(result.file).cards
  end

  @tag timeout: 120_000
  test "Sept 6 real-log slice: Eternal Venom is top on all seven Twin Fangs wipes" do
    Ecto.Adapters.SQL.Sandbox.mode(WeGoNext.Repo, {:shared, self()})
    path = Path.expand("../fixtures/tonight_sept6.txt", __DIR__)
    user = Accounts.get_or_create_default_user()
    assert {:ok, result} = Importer.import_log(path, user.id)
    assert result.new_encounters == 18
    assert Enum.all?(result.medallion_results, &match?({:ok, _}, &1))
    page = Tonight.load(result.file)
    wipes = Enum.filter(page.cards, &(&1.outcome == "Wipe" and &1.name == "The Twin Fangs"))
    assert length(wipes) == 7
    assert Enum.all?(wipes, &(&1.phase == :ready))
    assert Enum.map(wipes, & &1.top_blow.spell_name) == List.duplicate("Eternal Venom", 7)
    assert Enum.all?(wipes, &(&1.top_blow.count in 5..10))

    assert Enum.any?(page.repeating, fn boss ->
             Enum.any?(boss.blows, &(&1.spell_name == "Eternal Venom" and &1.pulls == 7))
           end)

    session = %{id: "tonight-replay", combat_log_file_id: result.file.id}

    assert {:ok, tool} =
             WeGoNext.Analysis.Tools.WipeCause.run(
               %{"pulls" => Enum.map(page.cards, & &1.dim_id)},
               session
             )

    assert Enum.map(page.repeating, & &1.encounter_name) == ["Sszorak", "The Twin Fangs"]
    sszorak = Enum.find(page.repeating, &(&1.encounter_name == "Sszorak"))
    assert Enum.any?(sszorak.blows, &(&1.spell_name == "Melee" and &1.pulls == 3))
    assert tool.data.recurring_across_wipes == page.repeating
    assert tool.data.model_calls == 0
  end
end
