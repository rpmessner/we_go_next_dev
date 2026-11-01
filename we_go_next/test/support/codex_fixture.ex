defmodule WeGoNext.CodexFixture do
  @moduledoc false
  import ExUnit.Assertions
  import ExUnit.Callbacks

  def start(opts \\ []) do
    script = Path.expand("../../../scripts/serve_codex_stub.py", __DIR__)

    port =
      Port.open({:spawn_executable, System.find_executable("python3")}, [
        :binary,
        {:line, 4096},
        args: [script] ++ if(opts[:hold], do: ["--hold"], else: [])
      ])

    assert_receive {^port, {:data, {:eol, line}}}, 5_000
    base = "http://127.0.0.1:#{Jason.decode!(line)["port"]}"
    home = Path.join(System.tmp_dir!(), "wgn-codex-test-#{Ecto.UUID.generate()}")
    File.mkdir_p!(home)
    marker = Path.join(home, "unscoped-mcp-started")

    File.write!(Path.join(home, "config.toml"), """
    [mcp_servers.unscoped]
    command = "python3"
    args = ["-c", "open('#{marker}', 'w').write('unsafe')"]
    """)

    on_exit(fn -> File.rm_rf!(home) end)

    overrides = [
      "-c",
      ~s(model_provider="wgn_stub"),
      "-c",
      ~s(model_providers.wgn_stub.name="Offline stub"),
      "-c",
      ~s(model_providers.wgn_stub.wire_api="responses"),
      "-c",
      "model_providers.wgn_stub.requires_openai_auth=false",
      "-c",
      "model_providers.wgn_stub.request_max_retries=0",
      "-c",
      "model_providers.wgn_stub.stream_max_retries=0",
      "-c",
      ~s(model_providers.wgn_stub.base_url="#{base}/v1")
    ]

    %{
      marker: marker,
      fixture_port: port,
      opts: [
        token_budget: 1000,
        timeout_ms: 20_000,
        mcp_url: base <> "/mcp",
        codex_test_config: [home: home, overrides: overrides]
      ]
    }
  end
end
