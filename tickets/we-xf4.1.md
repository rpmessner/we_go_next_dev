---
id: we-xf4.1
title: "Tracer: an Analysis session in Claude Code that lists pulls"
type: task
status: closed
priority: 2
parent: we-xf4
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-10-29
closed: 2026-10-29
close_reason: "Operator live check passed in Claude Code (foreman, 2026-10-29): session 19:29 made 5 Tool calls (session_context, list_pulls), 0 errors, after the prompt-arg fix in we-xf4.6. Code committed b7aded4; all criteria hold."
---

## What to build
The thinnest end-to-end Analysis session (spec decisions 1, 3, 4, 8, 9, 12, 17): the WeGoNext.Analysis context with the Tool behaviour and registry, a dev-only MCP endpoint guarded to loopback callers, the analysis-session prompt that mints a session and scopes it to a log, the analysis Postgres schema (sessions and Tool calls), and the first two Tools: session_context and list_pulls. Choose the MCP server library here (the one dependency allowed without asking).

## Interfaces
Produces: the Tool behaviour (name, description, input JSON schema, run with args and session context), the registry, the result envelope {data, evidence, truncated, next_cursor} with the cap and cursor helpers, the analysis session id every Tool takes as an argument, and the Tool-call recording. Every later Tool ticket consumes these.


## Acceptance
- [ ] From Claude Code, the operator connects to the dev MCP endpoint, invokes the analysis-session prompt (log argument, default most recent imported log) and gets a minted analysis session id plus minimal analyst instructions
- [ ] session_context returns the 2-3 KB snapshot (log, pulls, roster with class/spec/role, medallion freshness) scoped to the session log
- [ ] list_pulls(boss | night) returns pulls in the result envelope {data, evidence, truncated, next_cursor} under the ~8 KB cap
- [ ] Every Tool call writes a row (session, Tool, args, full result, size, duration, truncated, error) to the analysis schema; sessions table records start time and log
- [ ] Tools run in a read-only transaction (test proves a write fails); errors and the 5 s timeout come back as tool errors
- [ ] A non-loopback request to the MCP route is rejected (test); dev still binds 0.0.0.0 and Tidewave is unchanged
- [ ] Protocol-level test: tool listing, a call, an error-as-tool-result, the prompt
- [ ] mix test, credo, format, zero warnings

## Notes
- 2026-10-29 Ryan Messner: Live check 2026-10-29: Claude Code connected and minted a session (19:11) but the prompt failed on arguments: positional args put a boss name into 'log' (numeric id only) and blanks arrive as ""; both returned -32602 'protocol error'. Fix and a start_session Tool are folded into we-xf4.6. Re-run the live check after we-xf4.6 lands, then close this ticket.
