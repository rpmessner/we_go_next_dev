# Headless Analysis questions

`WeGoNext.Analysis.ask/3` starts one temporary supervised `:gen_statem` process per question. The runner stops after a terminal state, once any outstanding Tool result is appended. Retry, Continue, and verdict events restart a runner from its stored snapshot. Boot recovery marks interrupted thinking/calling_tool/writing questions failed and offers explicit Retry; it never replays paid requests. Recorded questions, messages, and Tool calls remain in Postgres.

## API

```elixir
{:ok, question, pid} = WeGoNext.Analysis.ask(
  %{"log" => "Archive-WoWCombatLog-090626_103607.txt", "boss" => "Sszorak", "pull_number" => 5},
  "Why did Sszorak pull 5 wipe: what was the first thing that went wrong?",
  subscribe: true,
  model: "claude-opus-5-5"
)

WeGoNext.Analysis.get_question(question.id)
WeGoNext.Analysis.question_event(question.id, :cancel)
WeGoNext.Analysis.question_event(question.id, :continue)
WeGoNext.Analysis.question_event(question.id, :retry)
```

`log` accepts an imported log id or a unique filename fragment, as in the existing Analysis startup. `boss` is optional. Additional scope fields describe the selected pull to the model; Tools remain pinned to the session's resolved log. Tool arguments cannot select another Analysis session.

The default model is `claude-opus-5-5`. `Analysis.models/0` returns the configured list. `:we_go_next, :analysis_models` is a map of model ids to modules implementing `Analysis.Provider`; its default maps `claude-opus-5-5` to `Analysis.Anthropic` and `gpt-6-astra` to `Analysis.Codex`. Unknown models are rejected before a new session is created. Set `model:` when starting an Analysis session. Pass `session_id:` to ask another question in that session; its model must match. Each question currently has its own message history. Follow-up context belongs to we-cqa.5.

`subscribe: true` subscribes before the process starts, avoiding a lost first event. Alternatively, call `Analysis.subscribe_question/1`. Phoenix.PubSub broadcasts on `analysis_question:QUESTION_UUID`:

```elixir
{:analysis_question, question_id, {:state, state_atom}}
{:analysis_question, question_id, {:text_delta, text}}
{:analysis_question, question_id, {:usage, usage_map}}
{:analysis_question, question_id, {:answer, text}}
{:analysis_question, question_id, {:error, reason}}
```

State and answer notifications follow persistence. Text deltas are provisional until the complete assistant message is stored. A failed transition write returns/broadcasts an error and stops paid work; failure-state persistence is best-effort if the database remains unavailable. `QuestionRunner.snapshot/1` reads a running process or its stored snapshot without restarting it. MCP `record_verdict` advances the persisted answer to `judged` through the lifecycle table, atomically with the verdict and Tool audit. Supply optional `question_id` for explicit identity; legacy calls can identify one exact stored answer. Ambiguous or unmatched in-app answers are rejected rather than judging an arbitrary question. External MCP sessions with no question rows keep their session-only verdicts.

A deterministic built-in can use `kind: :builtin, builtin_tool: {tool_name, args}`. It uses the same recorded executor and no model. This is the adapter entry point, not the built-in picker planned in we-cqa.8.

## Model and Tool requests

QuestionRunner calls the `Analysis.Provider` boundary. Its `request/5` contract covers normalized complete messages, provisional streaming notifications, Tool requests and usage. The adapter owns provider-specific caching hints; the runner owns Tool execution, limits, persistence and cancellation. The existing `Analysis.Anthropic` adapter calls `POST /v1/messages` through Req. It reads `ANTHROPIC_API_KEY` at request time. It does not log provider bodies or keys. Automatic HTTP retries are disabled; Retry is an explicit lifecycle event.

The system prompt reuses `priv/analysis/analyst.md`, the session identity, and the automatically loaded Playbooks. An appended instruction explains that the in-app session has already started. Tools come from the existing registry, excluding `start_session`. Both the Tool-definition prefix and system prompt have one-hour ephemeral cache breakpoints. Automatic caching also covers the growing history.

Requests disable parallel Tool use. The adapter accepts one Tool per model turn, matching the TLA+ model. An invalid or parallel Tool request gets error results and fails without executing Tools. Accepted calls go through `Analysis.call_tool/2`, including its registry validation, five-second read-only executor, bounded result, and `analysis.tool_calls` audit. A cancelled or timed-out question lets an outstanding Tool finish and stores its result without requesting another model turn.

The SSE decoder handles partial frames, Tool JSON, thinking signatures, errors, pings, unknown events, and cumulative usage. Completed Messages content is append-only. An incomplete stream fails rather than producing an answer. All usage fields are stored, including cache reads and writes. `Analysis.Budget` accounts for reported API spend, including partial streams and legacy transcripts. See [question limits](../state-machines/question-limits/README.md) for caps and accounting boundaries.

## Lifecycle and storage

The table is `Analysis.QuestionLifecycle`. Its [complete matrix](statecharts/question-lifecycle/implementation-matrix.md) and [diagram](statecharts/question-lifecycle/implementation.mmd) are generated from the same rows and checked by tests. The compile-time validator rejects unknown names, missing state/event pairs, and missing or ambiguous fallback rows.

The ten-minute timeout is a named `:gen_statem` timeout, not a state timeout. Changing from thinking to calling a Tool cannot cancel it. Retry and Continue replace the timeout. The last model turn is reserved for an answer by sending `tool_choice: none`. Continue is accepted only once and only after any outstanding Tool has returned.

Boot recovery also repairs outstanding Tool transcripts after Cancel/timeout without changing those terminal states. An interrupted Tool gets an error result describing its unknown outcome, not a replay. Runtime options such as HTTP test plugs are not persisted; `question_event/3` accepts fresh runner options when restarting.

The [runner model and chart](../state-machines/question-runner/README.md) cover stop/restart recovery.

The default request cap is 40, raised to 80 by Continue. `requests` counts admitted HTTP attempts, including failures; the existing `turns` and `model_calls` counters still count completed Tool or answer turns. Reported API spend stops at $5/session or $50 per selected log/night. Continue doubles the session allowance to $10 once, retains spend, and cannot raise the night cap. The page offers Cancel while running, Retry on failure, and Continue at a limit after any running Tool finishes. Partial text and the recorded evidence trail survive stopping and reload.

Migration `20261030210000_create_analysis_questions_and_messages.exs` changes only the `analysis` schema:

- `sessions.model` stores the operator's model choice.
- `questions` stores scope, question text, model, state, lifecycle snapshot, answer, and error.
- `messages` stores ordered session/question ownership, role, complete content blocks, stop reason, usage, and timestamp.

Foreign keys restrict deletion of referenced sessions and questions. There are no medallion writes or automatic dev migrations.

## Paid verification command

After the coordinator applies the migration and provides `ANTHROPIC_API_KEY` in the runtime environment, run from `we_go_next/`:

```sh
mix wgn.ask --log Archive-WoWCombatLog-090626_103607.txt --boss Sszorak --pull 5 --model claude-opus-5-5
```

This asks corpus Q1, prints the Analysis session and question ids, and prints the final answer. One question can make several paid Messages requests while it calls Tools. The model is instructed to cite every factual claim; citation accuracy still needs the operator's live verification.

Export the printed session id without an external transcript:

```sh
mix wgn.export_analysis --session ANALYSIS_UUID --output /tmp/analysis-in-app.jsonl
```

No paid API call was made during implementation.

## First live run (2026-10-31)

`mix wgn.ask --log Archive-WoWCombatLog-090626_103607.txt --boss Sszorak --pull 5` asked corpus Q1. The run was Analysis session `a5e057c4-55af-466f-9f20-84cb40792dbb`, question `d0519f30-80bd-4312-bb76-e25f053b665d`, and it ended `answered`.

- **Answer:** the first death was Kahnu at 2:35 to Mutilate, matching revision 2 of the reference. Claims carried citations and inferences were labelled. One factual slip: it called Mädz a Survival Hunter; the reference says Beast Mastery.
- **Calls:** 10 model requests and 9 Tool calls, including one `wipe_cause`.
- **Tokens:** 22 uncached input, 153,814 cache-read, 37,039 cache-write and 3,561 output.
- **Cost:** about $0.40 at the documented Opus 5.5 rates. The same question cost $4.20 in the Claude Code baseline and $1.37 in the post-promotion rerun.
- **Export:** `mix wgn.export_analysis` matched every Tool call.

## Codex subscription probe (we-cqa.10)

**Status: adapter and question-bound lease implemented; live Q1 remains coordinator-only.**
The operator approved whole-question limits on 2026-11-01. The subscription route
uses official Codex app-server, not platform keys, copied OAuth credentials, or
direct calls to the private ChatGPT backend. `gpt-6-astra` resolves only to the
Codex adapter. No live subscription question was run in this build.

### Evidence and reproduction

Probed `codex-cli 0.153.4` using its own `exec --help`, `app-server --help`, and
`app-server generate-json-schema --out /tmp/wgn-codex-schema`. The generated schema
matches the installed binary. Cross-checked against the versioned official
[app-server README](https://github.com/openai/codex/blob/rust-v0.153.4/codex-rs/app-server/README.md)
and [config schema](https://github.com/openai/codex/blob/rust-v0.153.4/codex-rs/core/config.schema.json).

Run from the repository root:

```sh
python3 scripts/probe_codex_analysis.py
```

This drives the **real official CLI**, both `exec --json` and `app-server --stdio`,
against a loopback Responses stub and a loopback Streamable HTTP MCP stub. It uses
an empty temporary HOME/CODEX_HOME, no sign-in, and an explicitly configured
unauthenticated local provider. The MCP stub has the same unannotated Tool shape
as our existing endpoint. Plugins, shell, multi-agent and apps are disabled.
No model or MCP request goes to the product database or a paid model provider.

Assertions observed: two model requests and one successful `list_pulls` call
inside **one** Codex turn; Tool arguments and result visible in item events;
streaming text and token-usage notifications from app-server; `turn/interrupt`
acknowledged with `{}` and then `turn/completed` with status `interrupted` while
the stub model request was held open. Exec totals from synthetic usage were
200 input, 40 cached input, 0 cache-write, 20 output, and 6 reasoning-output tokens.
These are **fixture values, not a live Q1 measurement**. Cost remains unknown,
not zero. The expected fallback-metadata warning is for the synthetic model id.

### Mapping to QuestionLifecycle

| Need | CLI surface and observed behavior | Lifecycle consequence |
|---|---|---|
| Progress/text | app-server `item/agentMessage/delta`, item started/completed; exec JSON emits completed message items | Prefer app-server for live deltas; existing `text_delta` notification can stay |
| Cancel | app-server `turn/interrupt(threadId, turnId)`; confirmed interrupted completion with local stub | Map Cancel/timeout to interrupt, wait for terminal acknowledgement, then stop the owned process if needed; no guarantee of remote token refund |
| Tool visibility | `mcpToolCall` items contain server, Tool, arguments, result/error; exec uses `mcp_tool_call` | Progress/audit data are available, but notifications are not a gate before execution |
| Tool permission | Unannotated MCP Tools under `approvalPolicy: never` fail unless explicitly approved in server config | `mcp_servers.analysis.default_tools_approval_mode="approve"` was verified with the unannotated stub; a production adapter must also pin session/question scope server-side |
| Model request cap | Stable `TurnStartParams` and config expose no max model-request count; a turn runs multiple model requests | Cannot count a Codex turn as one lifecycle turn and claim the 40-request cap is preserved |
| One Tool at a time / last request answer-only | No stable per-model-request Tool-choice control in turn/start | Cannot preserve `tool_requested`/`tool_returned`, final-answer reservation, or single in-flight Tool merely by translating events |
| Question wall time | App controls elapsed deadline and can interrupt | Ten-minute timer can remain; late MCP results need durable recording before runner shutdown |
| Tokens/cache | `thread/tokenUsage/updated` has `last` and cumulative `total`; exec reports question totals | Store source fields; do not sum cumulative snapshots or count cached/reasoning subsets twice |
| Cost | `account/usage/read` optionally returns `threadUsage.estimatedUsageUsdMicros`; nullable and explicitly estimated | Tokens are available; exact dollars are not. Store unknown cost as null, never $0 or API-list-price spend against the subscription |
| Retry/Continue | CLI can resume a thread, but owns internal retries/history | Explicit lifecycle Retry must not silently replay paid work. Probe first encountered automatic stream reconnects; local stub provider retries were set to zero |
| Caching hints | CLI owns its prompt/cache policy | Anthropic's one-hour cache hints cannot be promised for Codex |

### Implemented limit regimes

Claude retains the existing request table: 40 successful requests, one Tool at a
time, final request answer-only, ten-minute timer, and Continue once to 80.

Codex owns the internal model/Tool loop inside one app-server turn. The runner
uses `regime: :question`: a ten-minute wall deadline and cumulative **reported**
`totalTokens`, including input and output (cached/reasoning counts are subsets).
Set an operator-approved positive `ANALYSIS_CODEX_TOKEN_BUDGET`; there is no invented
default. Missing configuration rejects the question. Token notifications can lag
upstream work: stop at the first reported crossing, not a promise of zero token
overshoot. The final answer is not accepted after a crossing. Usage snapshots
persist the cumulative count; Retry retains it, and Continue doubles the original
cap once. Retry/Continue re-arm the wall timer, as in the existing lifecycle.
Codex internal reconnect/retry policy belongs to the CLI and stays within that
question deadline; it is not a Claude-style per-request cap.

Cost is stored as `cost_usd: null, cost_kind: unknown` and displayed as **Cost
unknown**, never zero or API-price spend. The CLI owns caching. The completed
agent-message item supplies the final answer; provisional deltas are progress,
not a successful answer on their own.

Each CLI attempt receives a random, memory-only `/analysis/mcp/:lease` capability.
Admission checks the live runner, deadline, and exact Analysis session. Caller
session substitutions, batch requests, prompts, `start_session`, and
`record_verdict` are denied. Cancel, token crossing, timeout, errors, and completion
revoke the lease; owner death fails closed. Already-admitted reads may finish and
are audited by `Analysis.call_tool/2`; revocation prevents new admissions, not
rollback of a read already executing. Tool completions also enter the question
transcript. No medallion write path is added.

Cancellation first revokes Tools, then asks the bridge to send `turn/interrupt`.
It waits up to two seconds for terminal acknowledgement, then terminates its
owned process group. The supervised task has a five-second shutdown backstop.
The lifetime pipe and `bwrap --die-with-parent` also stop local work on owner loss.
No remote token refund is promised.

### Config isolation and dependencies

Requires Python 3, the official `codex` CLI, and Linux `bwrap` with user namespaces.
Codex alone reads and refreshes its existing sign-in. Platform-key environment
variables are removed from the child environment; no application code reads or
copies credentials.

**Offline-reproduced gotcha:** both CLI and thread-level `mcp_servers` overrides
merge inherited entries. App-server has no `--ignore-user-config` flag. The bridge
therefore masks user/system `config.toml` with an empty file inside a private mount
namespace, without changing the host file or touching sign-in storage. A planted
unscoped MCP command must never start in adapter tests. Missing isolation fails
closed; there is no unscoped fallback. A temporary working directory and zero
project-document budget avoid loading repository instructions. Shell, plugins,
apps, web search and delegation are disabled/restricted. Astra exposes deferred
MCP Tools through its CLI-owned JavaScript orchestrator; the local stub covers
that `additional_tools`/custom-call wire shape as well as ordinary function calls.

### Coordinator-only live Q1 commands

Run from `we_go_next/`. Apply existing migrations only with coordinator approval;
this adapter adds no migration and needs no reimport or rebuild. Start the app's
HTTP endpoint in the **same BEAM** as `wgn.ask`, so its memory-only lease is visible.
Do not point a separate `mix wgn.ask` VM at an already running app's lease server.
Choose a free localhost port (4042 below) for the live command.

Run `mix ecto.migrate` if existing migrations are pending. The single-VM commands
below set `server: true` before invoking the normal task and exit after its answer. Supply `ANTHROPIC_API_KEY` through the existing runtime environment for
Claude. For Codex, sign in with official `codex login` beforehand if needed; never
supply a platform API key.

```sh
# Claude Q1 (paid API). This starts and stops its own localhost endpoint.
elixir -S mix run --no-start -e '
  cfg = Application.fetch_env!(:we_go_next, WeGoNextWeb.Endpoint)
  Application.put_env(:we_go_next, WeGoNextWeb.Endpoint, Keyword.merge(cfg, server: true, http: [ip: {127,0,0,1}, port: 4042]))
  Mix.Task.run("wgn.ask", ["--log", "Archive-WoWCombatLog-090626_103607.txt", "--boss", "Sszorak", "--pull", "5", "--model", "claude-opus-5-5"])'

# Codex Q1 (subscription). Set this variable to the operator-approved cap first.
: "${ANALYSIS_CODEX_TOKEN_BUDGET:?Set the approved positive question token cap}"
export ANALYSIS_CODEX_TOKEN_BUDGET
env -u OPENAI_API_KEY -u CHATGPT_API_KEY elixir -S mix run --no-start -e '
  cfg = Application.fetch_env!(:we_go_next, WeGoNextWeb.Endpoint)
  Application.put_env(:we_go_next, WeGoNextWeb.Endpoint, Keyword.merge(cfg, server: true, http: [ip: {127,0,0,1}, port: 4042]))
  Mix.Task.run("wgn.ask", ["--log", "Archive-WoWCombatLog-090626_103607.txt", "--boss", "Sszorak", "--pull", "5", "--model", "gpt-6-astra"])'
```

Export each printed session id with `mix wgn.export_analysis --session UUID
--output /tmp/PROVIDER-q1.jsonl`. Record Claude's measured usage/cost and Codex's
measured usage plus **cost unknown** here after the live runs. Account availability,
answer accuracy, and live spend remain unverified; stub token counts are not Q1
measurements.

## Live Q1 on both providers (2026-11-01)

Operator approved a 300,000-token Codex question cap (now the dev default in
`config/dev.exs`) and one live Q1 per provider. Both ran inside the running dev
server (same VM as the leased MCP endpoint) via `Analysis.ask/3`, Sszorak pull 5
on the Sept 6 log, after the we-cqa.11 killing-blow rebuild.

| | Claude Opus 5.5 | Codex gpt-6-astra |
|---|---|---|
| Session / question | `05cbedb5-…` / `047eddf2-a6d7-4c8e-902a-8ab242ce44ee` | `adc9f474-…` / `8aba4768-95fe-471d-8669-90923270ab4b` |
| Outcome | answered, 39 s | answered, 49 s |
| Model requests / Tool calls | 9 / 8 | 1 question turn / 73 |
| Tokens | 20 uncached in, 137,234 cache read, 33,602 cache write (1-hour TTL), 3,370 out | 224,388 in (181,376 cached), 1,626 out, 13 reasoning; 226,014 of the 300,000 cap |
| Cost | API-billed; slightly under the first run's tokens. The first run's "about $0.40" used the 5-minute write rate, but these writes are 1-hour writes; `Analysis.Budget` (we-cqa.3) prices each TTL | unknown (ChatGPT plan allowance), stored as null |

- **Claude answer:** first death Kahnu at 2:35 to Mutilate (matches the Q1
  reference), then Mädz to Tempest at 2:51 and Felthuzad to Ula'tek's Presence
  at 3:16 (no longer Fel Armor after we-cqa.11). Citations on claims, labelled
  inferences. It again calls Mädz a Survival Hunter (the reference says Beast
  Mastery).
- **Astra answer:** led with the first avoidable Tempest hit at 0:16 as "the
  first mechanic failure", then the same three deaths. A defensible reading of
  "first thing that went wrong", but not the reference's first-death framing;
  shorter, cited, inference labelled.
- **Astra Tool use:** 73 small calls in one turn, and 75% of the token cap.
  Codex's own loop pages aggressively; expect the cap to bite on broader
  questions.
- The first attempt failed before any model call: the runner's
  `mode: :savepoint` writes raised outside a transaction (fixed in 6268882).
