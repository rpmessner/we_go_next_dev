import Config

config :we_go_next, analysis_mcp_enabled: true

# Enable SQL sandbox for browser test isolation
config :we_go_next, sql_sandbox: true

# Keep watcher polling deterministic under the SQL sandbox. Tests can send
# :poll explicitly; idle deadlines remain real :gen_statem timeouts.
config :we_go_next, file_watcher_poll_interval_ms: false

# Tests drain document uploads explicitly.

# Keep generated encounter documents out of the dev store. ConnCase/FeatureCase
# still override this per test; this is the floor for plain ExUnit DB tests.
config :we_go_next,
  documents_root:
    Path.expand("../tmp/test_documents#{System.get_env("MIX_TEST_PARTITION")}", __DIR__)

# We run a server during Wallaby tests
config :we_go_next, WeGoNextWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("TEST_PORT", "4002"))],
  secret_key_base:
    "test_secret_key_base_that_is_at_least_64_bytes_long_for_testing_purposes_only",
  server: true

# Configure Wallaby
config :wallaby,
  driver: Wallaby.Chrome,
  chromedriver: [
    headless: true
  ],
  screenshot_dir: "tmp/wallaby_screenshots",
  screenshot_on_failure: true

# Use test database
config :we_go_next, WeGoNext.Repo,
  database: "we_go_next_test#{System.get_env("MIX_TEST_PARTITION")}",
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10,
  # Live readers share the import writer's sandbox connection during real-log replays.
  queue_target: 5_000,
  # 5 minutes for longer integration tests
  ownership_timeout: 300_000

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime
