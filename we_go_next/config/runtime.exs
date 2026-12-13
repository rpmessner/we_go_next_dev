import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# temporary application is started.

preview? = config_env() == :dev and System.get_env("PREVIEW") == "1"

if config_env() == :dev do
  if port = System.get_env("PORT") do
    config :we_go_next, WeGoNextWeb.Endpoint, http: [port: String.to_integer(port)]
  end

  if preview? do
    config :we_go_next, WeGoNextWeb.Endpoint, http: [ip: {127, 0, 0, 1}]
  end
end

if database_url = System.get_env("DATABASE_URL") do
  pool_size = String.to_integer(System.get_env("POOL_SIZE") || "10")

  config :we_go_next, WeGoNext.Repo,
    url: database_url,
    pool_size: pool_size,
    ssl: not preview?
end

if budget = System.get_env("ANALYSIS_CODEX_TOKEN_BUDGET") do
  config :we_go_next, analysis_codex_token_budget: String.to_integer(budget)
end

if documents_root = System.get_env("DOCUMENTS_ROOT") do
  config :we_go_next, documents_root: documents_root
end

if config_env() == :prod do
  run_migrations_on_boot? =
    System.get_env("RUN_MIGRATIONS_ON_BOOT", "true") in ["1", "true", "TRUE"]

  config :we_go_next, run_migrations_on_boot: run_migrations_on_boot?

  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"
  port = String.to_integer(System.get_env("PORT") || "4000")

  config :we_go_next, WeGoNextWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: port
    ],
    server: true,
    secret_key_base: secret_key_base
end
