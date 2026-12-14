---
id: we-c5q.2
title: "Which provider, client and model options fit a tool-using agent loop in Phoenix?"
type: decision
status: closed
priority: 2
parent: we-c5q
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: ["wayfinder:research"]
created: 2026-10-29
closed: 2026-10-29
close_reason: "Anthropic API via Req, session GenServer + PubSub; cached session ~$0.84 Opus / $0.42 Sonnet / $0.03 Haiku; caching mandatory"
---

## Question

What are the options for running a tool-use agent loop from Elixir/Phoenix, and what do they cost?

- Provider APIs with tool use and streaming (Anthropic Messages API first; note others only for comparison): tool-call protocol, streaming events, prompt caching, context limits, current model ids and per-token pricing.
- Elixir clients: Req directly vs existing libraries (e.g. anthropix, langchain for Elixir); maturity, streaming support, tool-call support.
- Streaming into LiveView and running tool calls in supervised BEAM processes.
- Rough cost per Analysis session for a plausible session shape (N turns, M tool calls, result sizes), per model tier.
- Data handling: what leaves the machine (player names, guild logs) and the provider's retention terms.

Findings feed the agent-runtime and model-tier decisions.


## Notes
- 2026-10-29 Ryan Messner: Resolution (research, 2026-10-29). Detail: docs/research/llm-agent-provider-options.md on local branch research/llm-provider-options (1d811cc).
  
  - Recommended: Anthropic Messages API via plain Req (repo is on Req 0.5; req_llm needs Req >= 0.6; langchain is mature but brings its own framework; anthropix stale). Small SSE parser needed for streaming.
  - Process shape: one GenServer per Analysis session under a DynamicSupervisor, PubSub to LiveView, Tool calls under Task.Supervisor with timeouts, Tool failures returned as is_error.
  - Pricing per MTok in/out: Fable 5.1 10/50, Opus 5.5 4/20, Sonnet 5.5 2/10, Haiku 5.5 0.10/0.50 (5x over 100K-token prompts). 1M context. Cache reads 0.05x (Opus/Sonnet).
  - Modelled session (8 turns, 20 tool calls, 15 KB prefix, 6 KB results): cached ~$0.84 Opus, ~$0.42 Sonnet, ~$0.03 Haiku; uncached about 5x more. Prompt caching is mandatory; prefer the 1-hour TTL because operators reply slowly between pulls. Switching model mid-session drops the cache.
  - Data: Tool results leave the machine (character names, GUIDs). Anthropic does not train on API traffic by default; 30-day retention. Aliasing names per session is an option for the Tool contract ticket.
  - TypeSafe Jev: callable from Req at its typed-decision endpoint, $0.042/M input (vendor), US-hosted. Jev Router via OpenRouter is a poor fit (loses Anthropic caching); direct Jev is a later option for Tool/Playbook selection and confidence-gated escalation.
  - Unconfirmed: some Anthropic details came from a cached reference (2026-10-06); the cost model's tokens-per-byte and output sizes are assumptions.
