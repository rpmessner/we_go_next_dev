---- MODULE Spec ----
EXTENDS Naturals, TLC
VARIABLES log, selected, phase, text, source, lastEvent, previousText, incoming
vars == <<log, selected, phase, text, source, lastEvent, previousText, incoming>>
Ids == {"one", "two"}
Init == /\ log = FALSE /\ selected = "none" /\ phase = "no_log"
        /\ text = FALSE /\ source = "none" /\ lastEvent = "snapshot"
        /\ previousText = FALSE /\ incoming = "none"
Snapshot ==
  \E hasLog \in BOOLEAN, id \in Ids \cup {"none"}, status \in {"running", "answered", "stopped"}:
    /\ log' = hasLog
    /\ selected' = id
    /\ phase' = IF ~hasLog THEN "no_log" ELSE IF id = "none" THEN "empty" ELSE status
    /\ text' = IF ~hasLog \/ id = "none" THEN FALSE
                ELSE IF status = "answered" THEN TRUE ELSE IF id = selected THEN text ELSE FALSE
    /\ source' = IF ~text' THEN "none" ELSE id
    /\ lastEvent' = "snapshot" /\ previousText' = text /\ incoming' = "none"
Delta ==
  \E id \in Ids:
    /\ incoming' = id
    /\ lastEvent' = "delta" /\ previousText' = text
    /\ text' = IF phase = "running" /\ selected = id THEN TRUE ELSE text
    /\ source' = IF phase = "running" /\ selected = id THEN id ELSE source
    /\ UNCHANGED <<log, selected, phase>>
Next == Snapshot \/ Delta
Specification == Init /\ [][Next]_vars
NoAnswerWithoutLog == ~log => ~text
OneAnswerAtATime == text => source = selected
LateDeltaCannotReplaceAnswer == lastEvent = "delta" /\ (phase # "running" \/ incoming # selected) => text = previousText
====
