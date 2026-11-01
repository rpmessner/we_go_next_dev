---- MODULE QuestionLifecycle ----
\* One question node plus its temporary runner process (we-g18.5).
\* Claude budget counts model turns (Limit abstracts $5 / 40 requests).
\* Codex abstracts a reported-token crossing, not per-request admission control.
EXTENDS Naturals

CONSTANTS Limit, RaisedLimit

CONSTANT Regime
\* Claude budgets requests; Codex budgets cumulative reported tokens per question.
\* A lease is valid only while its owning process runs an active question.
VARIABLES process, phase, kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict
vars == <<process, phase, kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

Running == {"thinking", "calling_tool", "writing"}
LeaseOpen == Regime = "codex" /\ process = "up" /\ phase \in Running
CostKind == IF Regime = "codex" THEN "unknown" ELSE "provider_usage"

Init ==
  /\ process = "up"
  /\ phase = "draft"
  /\ kind \in {"builtin", "agent"}
  /\ turns = 0 /\ cap = Limit /\ raised = FALSE
  /\ toolInFlight = FALSE /\ toolCalls = 0 /\ recorded = 0
  /\ timer = FALSE /\ modelCalls = 0 /\ verdict = FALSE

StartFailed ==
  /\ process = "up" /\ phase = "draft"
  /\ process' = "down" /\ phase' = "failed"
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

AskBuiltin ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase = "draft" /\ kind = "builtin"
  /\ phase' = "computing"
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

Computed ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase = "computing"
  /\ phase' = "answered"
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

AskAgent ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase = "draft" /\ kind = "agent"
  /\ phase' = "thinking" /\ timer' = TRUE
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, modelCalls, verdict>>

\* Fix 3: Tools may use the budget except its last turn, which is reserved for the answer.
ToolRequested ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ Regime = "claude"
  /\ phase = "thinking" /\ turns + 1 < cap
  /\ phase' = "calling_tool" /\ turns' = turns + 1 /\ modelCalls' = modelCalls + 1
  /\ toolInFlight' = TRUE /\ toolCalls' = toolCalls + 1
  /\ UNCHANGED <<kind, cap, raised, recorded, timer, verdict>>

OverLimit ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase = "thinking" /\ turns >= cap
  /\ phase' = "limit_hit"
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

\* Tool results are appended even after Cancel or timeout.
ToolReturned ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ toolInFlight
  /\ toolInFlight' = FALSE
  /\ recorded' = recorded + 1   \* Fix 2: the result is recorded in every state
  /\ IF phase = "calling_tool" THEN phase' = "thinking" ELSE UNCHANGED phase
  /\ UNCHANGED <<kind, turns, cap, raised, toolCalls, timer, modelCalls, verdict>>

AnswerStarted ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase = "thinking" /\ turns < cap
  /\ phase' = "writing"
  /\ turns' = IF Regime = "claude" THEN turns + 1 ELSE turns
  /\ modelCalls' = modelCalls + 1
  /\ UNCHANGED <<kind, cap, raised, toolInFlight, toolCalls, recorded, timer, verdict>>

AnswerDone ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase = "writing"
  /\ phase' = "answered" /\ timer' = FALSE
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, modelCalls, verdict>>

\* The 10-minute timer fires once, including while writing.
Timeout ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ timer
  /\ timer' = FALSE
  /\ IF phase \in Running   \* Fix 1: the timer stops writing too
       THEN phase' = "limit_hit"
       ELSE UNCHANGED phase
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, modelCalls, verdict>>

ApiError ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase \in {"thinking", "writing"}
  /\ phase' = "failed"
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

Retry ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase = "failed" /\ kind = "agent"
  /\ phase' = "thinking" /\ timer' = TRUE   \* Retry re-arms agent work; built-ins cannot Retry
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, modelCalls, verdict>>

Cancel ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase \in Running
  /\ phase' = "cancelled"
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

\* Fix 4: continuing waits for a Tool that is still running, so its late result is not
\* mistaken for the next call's result.
ContinueWithNewCap ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase = "limit_hit" /\ ~raised /\ ~toolInFlight
  /\ phase' = "thinking" /\ raised' = TRUE /\ cap' = RaisedLimit /\ timer' = TRUE
  /\ UNCHANGED <<kind, turns, toolInFlight, toolCalls, recorded, modelCalls, verdict>>

RecordVerdict ==
  /\ process = "up"
  /\ UNCHANGED process
  /\ phase \in {"answered", "judged"}
  /\ phase' = "judged" /\ verdict' = TRUE
  /\ UNCHANGED <<kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls>>

Stop ==
  /\ process = "up" /\ phase \in {"cancelled", "limit_hit", "answered", "judged", "failed"}
  /\ ~toolInFlight
  /\ process' = "down"
  /\ UNCHANGED <<phase, kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

Crash ==
  /\ process = "up" /\ (phase = "draft" \/ phase \in Running \/ toolInFlight)
  /\ process' = "lost"
  /\ UNCHANGED <<phase, kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

Recover ==
  /\ process = "lost"
  /\ process' = "down" /\ timer' = FALSE
  /\ phase' = IF phase = "draft" \/ phase \in Running THEN "failed" ELSE phase
  /\ toolInFlight' = FALSE /\ recorded' = toolCalls
  /\ UNCHANGED <<kind, turns, cap, raised, toolCalls, modelCalls, verdict>>

RestartOnDemand ==
  /\ process = "down" /\ phase \in {"failed", "limit_hit", "answered", "judged"}
  /\ process' = "up"
  /\ UNCHANGED <<phase, kind, turns, cap, raised, toolInFlight, toolCalls, recorded, timer, modelCalls, verdict>>

Done ==
  /\ phase \in {"cancelled", "limit_hit", "answered", "judged", "failed"}
  /\ UNCHANGED vars

\* The leased endpoint records CLI-owned Tool calls independently of model
\* requests. Admission is impossible after cancellation, expiry, or owner loss.
QuestionToolRecorded ==
  /\ LeaseOpen /\ toolCalls < RaisedLimit
  /\ toolCalls' = toolCalls + 1 /\ recorded' = recorded + 1
  /\ UNCHANGED <<process, phase, kind, turns, cap, raised, toolInFlight, timer, modelCalls, verdict>>

\* Usage can arrive in a burst after internal CLI requests. Stop at the first
\* reported crossing; unlike Claude this cannot promise zero upstream overshoot.
TokenBudgetExceeded ==
  /\ Regime = "codex" /\ process = "up" /\ phase \in Running
  /\ phase' = "limit_hit" /\ turns' = cap /\ timer' = FALSE
  /\ UNCHANGED <<process, kind, cap, raised, toolInFlight, toolCalls, recorded, modelCalls, verdict>>

Next ==
  \/ TokenBudgetExceeded \/ QuestionToolRecorded
  \/ StartFailed \/ AskBuiltin \/ Computed \/ AskAgent \/ ToolRequested \/ OverLimit \/ ToolReturned
  \/ AnswerStarted \/ AnswerDone \/ Timeout \/ ApiError \/ Retry \/ Cancel
  \/ ContinueWithNewCap \/ RecordVerdict \/ Stop \/ Crash \/ Recover \/ RestartOnDemand \/ Done

Spec == Init /\ [][Next]_vars

\* Keeps the retry loop finite for the model checker.
Bounded == turns <= RaisedLimit + 2 /\ modelCalls <= RaisedLimit + 2

\* Rules the reader agrees to.
BuiltinNeverCallsModel == kind = "builtin" => modelCalls = 0
StaysWithinBudget == turns <= cap
RunningHasTimer == phase \in Running => timer
EveryToolCallRecorded == ~toolInFlight => recorded = toolCalls
VerdictOnlyOnAnswers == verdict => phase = "judged"

CancelStopsToolAccess == Regime = "codex" /\ phase = "cancelled" => ~LeaseOpen
BudgetExceededStopsRun == Regime = "codex" /\ turns >= cap => phase \notin Running
NoFabricatedCost == Regime = "codex" => CostKind = "unknown"

DraftIsUnpaid == phase = "draft" => modelCalls = 0 /\ turns = 0 /\ ~timer /\ ~toolInFlight
NoStrandedDraft == process = "down" => phase # "draft"
StoppedIsQuiescent == process = "down" => phase \notin Running /\ ~toolInFlight
====
