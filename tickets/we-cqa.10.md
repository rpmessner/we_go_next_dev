---
id: we-cqa.10
title: "Provider-neutral agent loop with an OpenAI (Astra) adapter"
type: feature
status: closed
priority: 2
parent: we-cqa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-31
closed: 2026-11-01
close_reason: "Codex adapter merged a1fdb26 (+1fa77ac shim fix, 6268882 runner savepoint fix). Live Q1 on dev 2026-11-01: Claude answered in 39 s (9 requests, 8 Tools); Astra answered in 49 s (73 Tools, 226,014/300,000 tokens, cost unknown). Recorded in docs/ai-analysis/agent-loop.md (6e867f5). 300k cap is the dev default."
---

Operator request (2026-10-31): use ChatGPT Astra. The operator's CHATGPT_API_KEY is an OpenAI platform key (billed per token on the platform account, separate from the ChatGPT subscription; Astra's reported API price is about 2.5x Opus 5.5). The in-app loop is written against Anthropic's Messages API; this makes it provider-neutral, which the later Jev model-routing work also needs. Not started until the operator says so.


## Acceptance
- [ ] The question loop calls models through one provider behaviour (request, stream, Tool calls, usage, caching hints); the Anthropic client becomes one adapter
- [ ] An OpenAI adapter runs Astra with the same Tools, recording and limits, reading CHATGPT_API_KEY from the environment
- [ ] The model is chosen per Analysis session from a configured list (default claude-opus-5-5); cost accounting uses each provider's usage fields
- [ ] The question-lifecycle tests and the five TLA+ property tests pass against both adapters with stubbed APIs
- [ ] One live Q1 run on each provider, with cost recorded in docs/ai-analysis/agent-loop.md

## Notes
- 2026-10-31 Ryan Messner: Operator evidence (2026-10-31, OpenAI platform key list): the 'pi' platform key was created Oct 15 and last used Oct 15, so pi's Astra usage since then runs through ChatGPT sign-in (subscription), not a platform key. 'wgn-key' (created Oct 31, unused) is the CHATGPT_API_KEY; using it would bill per token. Two routes for Astra: (a) drive the Codex CLI, signed in with the plan, as the harness with our MCP Tools (subscription billing, coarser control: no per-turn limits/cancel/streaming/exact cost); (b) an OpenAI API adapter on wgn-key (per token, full control). Operator to choose.
- 2026-10-31 Ryan Messner: Operator answer (2026-10-31): wants Astra on the ChatGPT subscription the way pi does it (pi's openai-codex provider: Codex OAuth tokens in ~/.pi/agent/auth.json or ~/.codex/auth.json, requests to the ChatGPT backend chatgpt.com/backend-api, billed against plan Codex limits). Coordinator plan: subscription route = the app drives the official Codex CLI (headless exec or app-server), which owns sign-in and token refresh, with our Tools over MCP; the build first verifies what Codex exposes for streaming, cancel, per-turn limits and usage, and maps those onto the question-lifecycle machine. Rejected for now: calling the private ChatGPT backend directly with copied OAuth tokens (undocumented endpoint, app would hold account tokens). Anthropic adapter stays; per-session model choice. Not started until the operator says so.
- 2026-11-01 Ryan Messner: Operator decision (2026-11-01, foreman): Whole-question limits for Codex/Astra questions: wall time + token budget, cost shown as unknown/estimate, Tools scoped to the question. Claude questions keep today's per-request limits.
