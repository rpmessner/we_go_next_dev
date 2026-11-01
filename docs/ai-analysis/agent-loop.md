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

The default model is `claude-opus-5-5`. `Analysis.models/0` returns the configured list. `:we_go_next, :analysis_models` is a map of model ids to modules implementing `Analysis.Provider`; its default is `%{"claude-opus-5-5" => WeGoNext.Analysis.Anthropic}`. Unknown models are rejected before a new session is created. Set `model:` when starting an Analysis session. Pass `session_id:` to ask another question in that session; its model must match. Each question currently has its own message history. Follow-up context belongs to we-cqa.5.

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

The SSE decoder handles partial frames, Tool JSON, thinking signatures, errors, pings, unknown events, and cumulative usage. Completed Messages content is append-only. An incomplete stream fails rather than producing an answer. All usage fields are stored, including cache reads and writes. Dollar accounting and the nightly cap remain we-cqa.3.

## Lifecycle and storage

The table is `Analysis.QuestionLifecycle`. Its [complete matrix](statecharts/question-lifecycle/implementation-matrix.md) and [diagram](statecharts/question-lifecycle/implementation.mmd) are generated from the same rows and checked by tests. The compile-time validator rejects unknown names, missing state/event pairs, and missing or ambiguous fallback rows.

The ten-minute timeout is a named `:gen_statem` timeout, not a state timeout. Changing from thinking to calling a Tool cannot cancel it. Retry and Continue replace the timeout. The last model turn is reserved for an answer by sending `tool_choice: none`. Continue is accepted only once and only after any outstanding Tool has returned.

Boot recovery also repairs outstanding Tool transcripts after Cancel/timeout without changing those terminal states. An interrupted Tool gets an error result describing its unknown outcome, not a replay. Runtime options such as HTTP test plugs are not persisted; `question_event/3` accepts fresh runner options when restarting.

The [runner model and chart](../state-machines/question-runner/README.md) cover stop/restart recovery.

The default turn cap is 40, raised to 80 by Continue. Full spend/request accounting and operator-facing limit controls belong to we-cqa.3. The lifecycle counters follow the TLA+ abstraction: successful Tool or answer turns, rather than failed HTTP attempts.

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

**Status: probe complete; production Codex adapter blocked on lifecycle policy.**
The subscription route uses the official CLI, not `CHATGPT_API_KEY`, copied OAuth
credentials, or direct calls to the private ChatGPT backend. No live subscription
question was run in this build. Codex is deliberately absent from `Analysis.models/0`
until the contract below is resolved. Do not configure it as an Anthropic model.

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

### Decision required before activation

The present machine charges individual model requests and executes one Tool itself.
Codex executes MCP Tools and subsequent model requests **inside** `turn/start`.
Its stable notifications do not provide synchronous admission control. Treating
one whole Codex run as a single `Provider.request/5` would bypass the budget and
Tool-lifecycle invariants even if the final answer looked correct.

Choose one before continuing implementation:

1. **Provider-specific limits:** approve a Codex whole-question lifecycle with
   wall-time cancellation, token/quota reporting, unknown/estimated cost and a
   server-side scoped Tool-call budget. This changes the product's request-cap,
   Continue and outstanding-Tool semantics; model and test that table first.
2. **Keep exact lifecycle semantics:** investigate a mediated admission-control
   transport (for example the experimental dynamic-Tool request/response protocol
   plus an MCP gateway). This is not yet proven to expose/enforce every upstream
   request, and must not be sold as equivalent without a probe. It also differs
   from direct CLI MCP configuration.

The existing MCP endpoint accepts session ids supplied by the caller and has no
question-bound lease/cap. A direct CLI connection therefore does not enforce the
runner's scope or cancellation boundary. No production adapter is activated and
no lifecycle table/TLA+ model is changed in this phase. The five existing lifecycle
properties still test the Anthropic runner, **not a Codex-backed runner**.

### Coordinator-only live Q1 commands

Anthropic, from `we_go_next/`, after supplying its API key and applying migrations:

```sh
mix wgn.ask --log Archive-WoWCombatLog-090626_103607.txt --boss Sszorak --pull 5 --model claude-opus-5-5
```

There is no working in-app Codex command until the decision above is implemented.
If the coordinator explicitly approves a **standalone, non-equivalent** CLI Q1
probe, run against an already running app's existing MCP endpoint (replace 4000
only if the app uses a different port):

```sh
env -u OPENAI_API_KEY -u CHATGPT_API_KEY timeout --signal=INT --kill-after=10s 600s codex exec --json --ephemeral \
  --ignore-rules --sandbox read-only --model gpt-6-astra \
  --disable plugins --disable shell_tool --disable multi_agent --disable multi_agent_v2 --disable apps \
  -c 'model_provider="openai"' -c 'forced_login_method="chatgpt"' -c 'web_search="disabled"' \
  -c 'mcp_servers.analysis.url="http://127.0.0.1:4000/analysis/mcp"' \
  -c 'mcp_servers.analysis.default_tools_approval_mode="approve"' \
  'Use only the analysis MCP Tools. Start an Analysis session for log Archive-WoWCombatLog-090626_103607.txt and boss Sszorak. Read session_context and use its analyst instructions and Playbooks. Why did Sszorak pull 5 wipe: what was the first thing that went wrong? Cite every factual claim. Print the Analysis session id.' \
  > /tmp/wgn-codex-q1.jsonl
```

This command uses Codex's existing sign-in; it never reads auth files in our app.
The CLI model id `gpt-6-astra` is advertised in the installed CLI's model metadata;
availability on the operator's account is unverified. The standalone command is
not request-capped, does not create QuestionRunner messages, may inherit other
configured MCP servers, and is **not** evidence that we-cqa.10 acceptance is met.
Record its emitted tokens and `cost: unknown` unless the official CLI supplies an
explicit estimate; retain the distinction between estimate and billed spend.
Leave both live Q1 runs and their new cost rows to the coordinator.
