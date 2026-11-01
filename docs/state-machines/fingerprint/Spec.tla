---- MODULE Spec ----
EXTENDS Naturals
VARIABLES phase, comparison, observed, stored, previous, event
vars == <<phase, comparison, observed, stored, previous, event>>

Init ==
  /\ phase \in {"empty", "legacy"}
  /\ comparison = "none"
  /\ observed = 0 /\ stored = 0
  /\ previous = phase /\ event = "restore"

Refresh ==
  /\ observed' \in 0..2
  /\ previous' = phase /\ event' = "refresh"
  /\ IF phase \in {"empty", "provisional"}
        THEN /\ phase' = IF observed' = 2 THEN "stable"
                          ELSE IF observed' = 1 THEN "provisional" ELSE "empty"
             /\ stored' = observed'
        ELSE /\ UNCHANGED <<phase, stored>>
  /\ comparison' = "none"

Archive ==
  /\ previous' = phase /\ event' = "archive"
  /\ comparison' = CASE phase = "empty" -> "weak"
                       [] phase = "provisional" -> "prefix"
                       [] OTHER -> "head"
  /\ UNCHANGED <<phase, observed, stored>>

Next == Refresh \/ Archive
Spec == Init /\ [][Next]_vars
StableFrozen == previous = "stable" => phase = "stable"
LegacyNoGuessedLength == previous = "legacy" => phase = "legacy"
WeakOnlyEmpty == comparison = "weak" <=> (event = "archive" /\ phase = "empty")
ExactPrefix == comparison = "prefix" <=> (event = "archive" /\ phase = "provisional")
FullHeadRequired == comparison = "head" <=> (event = "archive" /\ phase \in {"stable", "legacy"})
RefreshClassifies == (event = "refresh" /\ previous \in {"empty", "provisional"}) =>
  /\ stored = observed
  /\ phase = IF observed = 2 THEN "stable" ELSE IF observed = 1 THEN "provisional" ELSE "empty"
====
