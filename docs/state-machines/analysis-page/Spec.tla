---- MODULE Spec ----
EXTENDS Naturals, TLC
VARIABLES log, selected, scope, phase, text, source, lastEvent, previousText, incoming,
          tab, inspector, picker, choice, parent, pickerReturn, lastReturn
vars == <<log, selected, scope, phase, text, source, lastEvent, previousText, incoming,
          tab, inspector, picker, choice, parent, pickerReturn, lastReturn>>
Ids == {"one", "two"}
Scopes == {"night", "encounter", "pull", "mechanic"}
Tabs == {"answer", "evidence", "checked", "verdict"}
Choices == {"free_text", "deterministic", "guided"}
Position == [selected |-> selected, scope |-> scope, tab |-> tab, inspector |-> inspector, choice |-> choice, parent |-> parent]
Init == /\ log = FALSE /\ selected = "none" /\ scope = "none" /\ phase = "no_log"
        /\ text = FALSE /\ source = "none" /\ lastEvent = "snapshot"
        /\ previousText = FALSE /\ incoming = "none"
        /\ tab = "answer" /\ inspector = FALSE /\ picker = FALSE /\ choice = "free_text"
        /\ parent = "none" /\ pickerReturn = "none" /\ lastReturn = "none"
Snapshot ==
  \E hasLog \in BOOLEAN, id \in Ids \cup {"none"}, newScope \in Scopes, status \in {"running", "answered", "stopped"}:
    LET same == hasLog /\ log /\ id = selected /\ newScope = scope IN
    /\ log' = hasLog /\ selected' = id /\ scope' = IF hasLog THEN newScope ELSE "none"
    /\ phase' = IF ~hasLog THEN "no_log" ELSE IF id = "none" THEN "empty" ELSE status
    /\ text' = IF ~hasLog \/ id = "none" THEN FALSE
                ELSE IF status = "answered" THEN TRUE ELSE IF same THEN text ELSE FALSE
    /\ source' = IF ~text' THEN "none" ELSE id
    /\ lastEvent' = "snapshot" /\ previousText' = text /\ incoming' = "none" /\ lastReturn' = "none"
    /\ tab' = IF same THEN tab ELSE "answer"
    /\ inspector' = IF same THEN inspector ELSE FALSE
    /\ picker' = IF same THEN picker ELSE FALSE
    /\ choice' = IF same THEN choice ELSE "free_text"
    /\ parent' = IF same THEN parent ELSE "none"
    /\ pickerReturn' = IF same THEN pickerReturn ELSE "none"
Delta ==
  \E id \in Ids:
    /\ incoming' = id /\ lastEvent' = "delta" /\ previousText' = text /\ lastReturn' = "none"
    /\ text' = IF phase = "running" /\ selected = id THEN TRUE ELSE text
    /\ source' = IF phase = "running" /\ selected = id THEN id ELSE source
    /\ UNCHANGED <<log, selected, scope, phase, tab, inspector, picker, choice, parent, pickerReturn>>
SelectTab ==
  \E t \in Tabs:
    /\ log /\ selected # "none" /\ tab' = t /\ inspector' = FALSE
    /\ lastEvent' = "ui" /\ lastReturn' = "none"
    /\ UNCHANGED <<log, selected, scope, phase, text, source, previousText, incoming, picker, choice, parent, pickerReturn>>
OpenInspector ==
  /\ log /\ selected # "none" /\ inspector' = TRUE
  /\ lastEvent' = "ui" /\ lastReturn' = "none"
  /\ UNCHANGED <<log, selected, scope, phase, text, source, previousText, incoming, tab, picker, choice, parent, pickerReturn>>
CloseInspector ==
  /\ inspector' = FALSE /\ lastEvent' = "ui" /\ lastReturn' = "none"
  /\ UNCHANGED <<log, selected, scope, phase, text, source, previousText, incoming, tab, picker, choice, parent, pickerReturn>>
OpenPicker ==
  /\ log /\ ~picker /\ picker' = TRUE /\ inspector' = FALSE /\ pickerReturn' = Position
  /\ lastEvent' = "ui" /\ lastReturn' = "none"
  /\ UNCHANGED <<log, selected, scope, phase, text, source, previousText, incoming, tab, choice, parent>>
FollowUp ==
  /\ log /\ selected # "none" /\ phase = "answered" /\ ~picker
  /\ picker' = TRUE /\ pickerReturn' = Position /\ inspector' = FALSE
  /\ parent' = selected /\ choice' = "free_text"
  /\ lastEvent' = "ui" /\ lastReturn' = "none"
  /\ UNCHANGED <<log, selected, scope, phase, text, source, previousText, incoming, tab>>
CancelPicker ==
  /\ picker /\ picker' = FALSE /\ lastReturn' = pickerReturn /\ pickerReturn' = "none"
  /\ tab' = pickerReturn.tab /\ inspector' = pickerReturn.inspector
  /\ choice' = pickerReturn.choice /\ parent' = pickerReturn.parent
  /\ lastEvent' = "cancel"
  /\ UNCHANGED <<log, selected, scope, phase, text, source, previousText, incoming>>
ChooseQuestion ==
  \E c \in Choices:
    /\ picker /\ picker' = FALSE /\ choice' = c /\ pickerReturn' = "none"
    /\ lastEvent' = "ui" /\ lastReturn' = "none"
    /\ UNCHANGED <<log, selected, scope, phase, text, source, previousText, incoming, tab, inspector, parent>>
Next == Snapshot \/ Delta \/ SelectTab \/ OpenInspector \/ CloseInspector \/ OpenPicker \/ CancelPicker \/ ChooseQuestion \/ FollowUp
Specification == Init /\ [][Next]_vars
NoAnswerWithoutLog == ~log => ~text
OneAnswerAtATime == text => source = selected
LateDeltaCannotReplaceAnswer == lastEvent = "delta" /\ (phase # "running" \/ incoming # selected) => text = previousText
InspectorHasAnswer == inspector => log /\ selected # "none"
KnownTab == tab \in Tabs
PickerHasLog == picker => log
KnownChoice == choice \in Choices
QuestionHasScope == log /\ selected # "none" => scope \in Scopes
FollowUpKeepsParent == parent # "none" => log /\ selected = parent
PickerRemembersPosition == picker => pickerReturn.selected = selected /\ pickerReturn.scope = scope
CancelReturnsWhereOpened == lastEvent = "cancel" => Position = lastReturn
\* Diagram-only quotient. Correctness is checked separately with Spec.cfg, without VIEW.
ChartView == <<phase, picker>>
====
