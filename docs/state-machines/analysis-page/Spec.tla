---- MODULE Spec ----
EXTENDS Naturals, TLC
VARIABLES log, selected, phase, text, source, lastEvent, previousText, incoming, tab, inspector
vars == <<log, selected, phase, text, source, lastEvent, previousText, incoming, tab, inspector>>
Ids == {"one", "two"}
Tabs == {"answer", "evidence", "checked", "verdict"}
Init == /\ log = FALSE /\ selected = "none" /\ phase = "no_log"
        /\ text = FALSE /\ source = "none" /\ lastEvent = "snapshot"
        /\ previousText = FALSE /\ incoming = "none"
        /\ tab = "answer" /\ inspector = FALSE
Snapshot ==
  \E hasLog \in BOOLEAN, id \in Ids \cup {"none"}, status \in {"running", "answered", "stopped"}:
    /\ log' = hasLog /\ selected' = id
    /\ phase' = IF ~hasLog THEN "no_log" ELSE IF id = "none" THEN "empty" ELSE status
    /\ text' = IF ~hasLog \/ id = "none" THEN FALSE
                ELSE IF status = "answered" THEN TRUE ELSE IF id = selected THEN text ELSE FALSE
    /\ source' = IF ~text' THEN "none" ELSE id
    /\ lastEvent' = "snapshot" /\ previousText' = text /\ incoming' = "none"
    /\ tab' = IF id = selected /\ id # "none" THEN tab ELSE "answer"
    /\ inspector' = IF hasLog /\ id = selected /\ id # "none" THEN inspector ELSE FALSE
Delta ==
  \E id \in Ids:
    /\ incoming' = id /\ lastEvent' = "delta" /\ previousText' = text
    /\ text' = IF phase = "running" /\ selected = id THEN TRUE ELSE text
    /\ source' = IF phase = "running" /\ selected = id THEN id ELSE source
    /\ UNCHANGED <<log, selected, phase, tab, inspector>>
SelectTab ==
  \E t \in Tabs:
    /\ log /\ selected # "none" /\ tab' = t /\ inspector' = FALSE
    /\ UNCHANGED <<log, selected, phase, text, source, lastEvent, previousText, incoming>>
OpenInspector ==
  /\ log /\ selected # "none" /\ inspector' = TRUE
  /\ UNCHANGED <<log, selected, phase, text, source, lastEvent, previousText, incoming, tab>>
CloseInspector ==
  /\ inspector' = FALSE
  /\ UNCHANGED <<log, selected, phase, text, source, lastEvent, previousText, incoming, tab>>
Next == Snapshot \/ Delta \/ SelectTab \/ OpenInspector \/ CloseInspector
Specification == Init /\ [][Next]_vars
NoAnswerWithoutLog == ~log => ~text
OneAnswerAtATime == text => source = selected
LateDeltaCannotReplaceAnswer == lastEvent = "delta" /\ (phase # "running" \/ incoming # selected) => text = previousText
InspectorHasAnswer == inspector => log /\ selected # "none"
KnownTab == tab \in Tabs
====
