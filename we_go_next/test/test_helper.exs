# Wipe test-generated encounter documents from previous runs.
File.rm_rf!(Application.fetch_env!(:we_go_next, :documents_root))

ExUnit.start()

# Chromium blocks 4045 (NFS lockd) unless explicitly allowed. Worktree previews
# use it as a loopback-only test HTTP port; keep the exception test-scoped.
if System.get_env("TEST_PORT") == "4045" do
  capabilities =
    Wallaby.Chrome.default_capabilities()
    |> update_in([:chromeOptions, :args], &(&1 ++ ["--explicitly-allowed-ports=4045"]))

  options = Application.get_env(:wallaby, :chromedriver, [])
  Application.put_env(:wallaby, :chromedriver, Keyword.put(options, :capabilities, capabilities))
end

case Application.ensure_all_started(:wallaby) do
  {:ok, _} ->
    Application.put_env(:wallaby, :base_url, WeGoNextWeb.Endpoint.url())

  {:error, _} ->
    IO.puts("\n⚠️  Wallaby failed to start - feature tests will be skipped\n")
end
