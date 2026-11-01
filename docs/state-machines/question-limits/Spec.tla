----------------------------- MODULE Spec -----------------------------
EXTENDS Naturals, TLC
CONSTANTS RequestLimit, RaisedRequestLimit, SpendLimit, RaisedSpendLimit, NightLimit
VARIABLES phase, requests, cap, spendCap, raised, spent, night, base, report,
          answerOnly, admitted, priorRequests, priorSpent, priorNight
vars == <<phase, requests, cap, spendCap, raised, spent, night, base, report,
          answerOnly, admitted, priorRequests, priorSpent, priorNight>>

Init == /\ phase = "thinking" /\ requests = 0 /\ cap = RequestLimit
        /\ spendCap = SpendLimit /\ raised = FALSE /\ spent = 0 /\ night = 0
        /\ base = 0 /\ report = 0 /\ answerOnly = FALSE /\ admitted = FALSE
        /\ priorRequests = 0 /\ priorSpent = 0 /\ priorNight = 0

AdmitRequest ==
  /\ phase = "thinking" /\ requests < cap /\ spent < spendCap /\ night < NightLimit
  /\ phase' = "active" /\ requests' = requests + 1
  /\ base' = spent /\ report' = 0 /\ answerOnly' = (requests + 1 = cap)
  /\ admitted' = TRUE /\ priorRequests' = requests /\ priorSpent' = spent /\ priorNight' = night
  /\ UNCHANGED <<cap, spendCap, raised, spent, night>>

StopAtCap ==
  /\ phase = "thinking" /\ (requests >= cap \/ spent >= spendCap \/ night >= NightLimit)
  /\ phase' = "limit_hit"
  /\ UNCHANGED <<requests, cap, spendCap, raised, spent, night, base, report, answerOnly,
                 admitted, priorRequests, priorSpent, priorNight>>

ReportUsage ==
  /\ phase = "active" /\ report < 2
  /\ report' \in report..2
  /\ spent' = base + report' /\ night' = night + (report' - report)
  /\ phase' = IF spent' >= spendCap \/ night' >= NightLimit THEN "limit_hit" ELSE phase
  /\ UNCHANGED <<requests, cap, spendCap, raised, base, answerOnly, admitted,
                 priorRequests, priorSpent, priorNight>>

ToolResponse ==
  /\ phase = "active" /\ ~answerOnly /\ phase' = "thinking"
  /\ UNCHANGED <<requests, cap, spendCap, raised, spent, night, base, report, answerOnly,
                 admitted, priorRequests, priorSpent, priorNight>>

ApiError ==
  /\ phase = "active" /\ phase' = "failed"
  /\ UNCHANGED <<requests, cap, spendCap, raised, spent, night, base, report, answerOnly,
                 admitted, priorRequests, priorSpent, priorNight>>

Answer ==
  /\ phase = "active" /\ phase' = "answered"
  /\ UNCHANGED <<requests, cap, spendCap, raised, spent, night, base, report, answerOnly,
                 admitted, priorRequests, priorSpent, priorNight>>

Retry ==
  /\ phase = "failed" /\ phase' = "thinking"
  /\ UNCHANGED <<requests, cap, spendCap, raised, spent, night, base, report, answerOnly,
                 admitted, priorRequests, priorSpent, priorNight>>

Continue ==
  /\ phase = "limit_hit" /\ ~raised /\ night < NightLimit
  /\ phase' = "thinking" /\ raised' = TRUE /\ cap' = RaisedRequestLimit /\ spendCap' = RaisedSpendLimit
  /\ UNCHANGED <<requests, spent, night, base, report, answerOnly,
                 admitted, priorRequests, priorSpent, priorNight>>

OtherApiQuestionSpends ==
  /\ night < NightLimit /\ night' = night + 1
  /\ UNCHANGED <<phase, requests, cap, spendCap, raised, spent, base, report, answerOnly,
                 admitted, priorRequests, priorSpent, priorNight>>

Done == phase \in {"limit_hit", "failed", "answered"} /\ UNCHANGED vars
Next == AdmitRequest \/ StopAtCap \/ ReportUsage \/ ToolResponse \/ ApiError \/ Answer
        \/ Retry \/ Continue \/ OtherApiQuestionSpends \/ Done
Spec == Init /\ [][Next]_vars
ChartView == <<phase, answerOnly, raised, requests, spent >= spendCap, night >= NightLimit>>

AttemptsWithinCap == requests <= cap
AdmissionChecksAllCaps == admitted => priorRequests < cap /\ priorSpent < spendCap /\ priorNight < NightLimit
FinalRequestIsAnswerOnly == phase = "active" /\ requests = cap => answerOnly
ReportedUsageNotDoubleCounted == spent = base + report
SpendNeverForgotten == night >= spent
ContinueKeepsNightCap == raised => cap = RaisedRequestLimit /\ spendCap = RaisedSpendLimit
=============================================================================
