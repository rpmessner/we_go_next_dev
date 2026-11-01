---- MODULE AppFlow ----
\* UI navigation only. Question execution belongs to question-runner.
EXTENDS Naturals
VARIABLES screen, pickerFrom, scope, question, lastAction, cancelledFrom, returnToDock
vars == <<screen, pickerFrom, scope, question, lastAction, cancelledFrom, returnToDock>>
Screens == {"tonight", "encounter", "docked", "failures", "choose_log", "picker", "question", "inspector", "recap_jump"}
Ids == {"one", "two"}
Init ==
  /\ screen = "tonight" /\ pickerFrom = "none" /\ scope = "none"
  /\ question = "none" /\ lastAction = "init" /\ cancelledFrom = "none"
  /\ returnToDock = FALSE
Go(to, action) ==
  /\ screen' = to /\ lastAction' = action /\ cancelledFrom' = "none"
  /\ UNCHANGED <<pickerFrom, scope, question, returnToDock>>
OpenPullCard == /\ screen = "tonight" /\ Go("encounter", "navigate")
OpenFailures == /\ screen = "tonight" /\ Go("failures", "navigate")
BackToTonight == /\ screen \in {"encounter", "failures", "question"} /\ Go("tonight", "navigate")
Entry(from, newScope, to) ==
  /\ screen = from /\ screen' = to /\ pickerFrom' = from /\ scope' = newScope
  /\ lastAction' = "entry" /\ cancelledFrom' = "none"
  /\ question' = IF from = "docked" THEN question ELSE "none"
  /\ returnToDock' = (from \in {"encounter", "docked"})
AskWhy == Entry("tonight", "pull", "picker")
AskAboutPull == Entry("encounter", "pull", "picker")
AskFromDock == Entry("docked", "pull", "picker")
AskAboutMechanic == Entry("failures", "mechanic", "choose_log")
ChooseLog == /\ screen = "choose_log" /\ Go("picker", "choose_log")
AskFollowUp ==
  /\ screen = "question" /\ screen' = "picker" /\ pickerFrom' = "question"
  /\ lastAction' = "entry" /\ cancelledFrom' = "none" /\ returnToDock' = FALSE
  /\ UNCHANGED <<scope, question>>
Ask ==
  /\ screen = "picker" /\ screen' = IF returnToDock THEN "docked" ELSE "question"
  /\ question' \in Ids /\ lastAction' = "submit" /\ cancelledFrom' = "none"
  /\ UNCHANGED <<pickerFrom, scope, returnToDock>>
CancelPicker ==
  /\ screen \in {"picker", "choose_log"} /\ screen' = pickerFrom
  /\ lastAction' = "cancel" /\ cancelledFrom' = pickerFrom
  /\ UNCHANGED <<pickerFrom, scope, question, returnToDock>>
OpenInspector == /\ screen = "question" /\ Go("inspector", "inspect")
CloseInspector == /\ screen = "inspector" /\ Go("question", "close")
JumpToRecap == /\ screen = "question" /\ Go("recap_jump", "recap")
BackToAnswer == /\ screen = "recap_jump" /\ Go("question", "back")
OpenPanel ==
  /\ screen = "encounter" /\ screen' = "docked" /\ scope' = "pull"
  /\ question' \in Ids \cup {"none"} /\ lastAction' = "panel" /\ cancelledFrom' = "none"
  /\ UNCHANGED <<pickerFrom, returnToDock>>
SelectDockQuestion ==
  /\ screen = "docked" /\ question' \in Ids /\ lastAction' = "select" /\ cancelledFrom' = "none"
  /\ UNCHANGED <<screen, pickerFrom, scope, returnToDock>>
ClosePanel == /\ screen = "docked" /\ Go("encounter", "close")
OpenFullAnalysis == /\ screen = "docked" /\ Go("question", "full")
Next ==
  \/ OpenPullCard \/ OpenFailures \/ BackToTonight \/ AskWhy \/ AskAboutPull
  \/ AskAboutMechanic \/ ChooseLog \/ AskFollowUp \/ Ask \/ CancelPicker \/ OpenInspector
  \/ CloseInspector \/ JumpToRecap \/ BackToAnswer \/ OpenPanel \/ SelectDockQuestion
  \/ ClosePanel \/ OpenFullAnalysis \/ AskFromDock
Spec == Init /\ [][Next]_vars
AlwaysOnAScreen == screen \in Screens
QuestionHasScope == screen \in {"question", "inspector", "recap_jump"} => scope \in {"night", "pull", "mechanic"}
PanelIsPullScoped == screen = "docked" => scope = "pull"
CancelReturnsWhereOpened == screen \in {"picker", "choose_log"} => pickerFrom \in {"tonight", "encounter", "docked", "failures", "question"}
CancelRestoresOrigin == lastAction = "cancel" => screen = cancelledFrom
MechanicNeedsExplicitLog == screen = "choose_log" => scope = "mechanic" /\ pickerFrom = "failures"
FullKeepsQuestion == [][((screen = "docked" /\ screen' = "question") => question' = question /\ scope' = scope)]_vars
CancelKeepsScope == [][((lastAction' = "cancel") => scope' = scope)]_vars
CancelKeepsQuestion == [][((lastAction' = "cancel") => question' = question)]_vars
BackReturnsToAnswer == [][((screen = "recap_jump" /\ screen' # "recap_jump") => screen' = "question" /\ question' = question)]_vars
====
