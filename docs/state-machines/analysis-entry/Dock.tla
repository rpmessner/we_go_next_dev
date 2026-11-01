---- MODULE Dock ----
EXTENDS Naturals
VARIABLES phase, selected, text, owner, previousText, lastEvent, incoming
vars == <<phase, selected, text, owner, previousText, lastEvent, incoming>>
Ids == {"one", "two"}
Phases == {"closed", "empty", "running", "answered", "stopped"}
Init == /\ phase = "closed" /\ selected = "none" /\ text = FALSE /\ owner = "none"
        /\ previousText = FALSE /\ lastEvent = "snapshot" /\ incoming = "none"
Snapshot ==
  \E nextPhase \in Phases, id \in Ids:
    /\ phase' = nextPhase
    /\ selected' = IF nextPhase \in {"closed", "empty"} THEN "none" ELSE id
    /\ text' = IF selected' = "none" THEN FALSE
               ELSE IF nextPhase = "answered" THEN TRUE ELSE IF selected' = selected THEN text ELSE FALSE
    /\ owner' = IF text' THEN selected' ELSE "none"
    /\ previousText' = text /\ lastEvent' = "snapshot" /\ incoming' = "none"
Delta ==
  \E id \in Ids:
    /\ incoming' = id /\ lastEvent' = "delta" /\ previousText' = text
    /\ text' = IF phase = "running" /\ selected = id THEN TRUE ELSE text
    /\ owner' = IF phase = "running" /\ selected = id THEN id ELSE owner
    /\ UNCHANGED <<phase, selected>>
Next == Snapshot \/ Delta
Spec == Init /\ [][Next]_vars
KnownPhase == phase \in Phases
ClosedIsEmpty == phase \in {"closed", "empty"} => selected = "none" /\ ~text
OnlySelectedText == text => owner = selected /\ selected \in Ids
LateDeltaIgnored == lastEvent = "delta" /\ (phase # "running" \/ selected # incoming) => text = previousText
====
