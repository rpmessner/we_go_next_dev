| From | Event | Guard | To | Effects |
|---|---|---|---|---|
| no_log | snapshot | no_log | no_log | restore |
| no_log | snapshot | empty | empty | restore |
| no_log | snapshot | running | running | restore |
| no_log | snapshot | answered | answered | restore |
| no_log | snapshot | always | stopped | restore |
| no_log | delta | selected | no_log | append |
| no_log | delta | always | no_log |  |
| no_log | tab | valid_tab | no_log | set_tab |
| no_log | tab | always | no_log |  |
| no_log | inspect | has_question | no_log | inspect |
| no_log | inspect | always | no_log |  |
| no_log | close_inspector | always | no_log | close_inspector |
| no_log | open_picker | can_open_picker | no_log | open_picker |
| no_log | open_picker | always | no_log |  |
| no_log | enter_picker | can_open_picker | no_log | set_origin, open_picker |
| no_log | enter_picker | always | no_log |  |
| no_log | cancel_picker | external_picker | no_log | cancel_picker, return_to_origin |
| no_log | cancel_picker | picker_open | no_log | cancel_picker |
| no_log | cancel_picker | always | no_log |  |
| no_log | follow_up | can_follow_up | no_log | open_picker, follow_up |
| no_log | follow_up | always | no_log |  |
| no_log | choose_question | valid_choice | no_log | choose_question |
| no_log | choose_question | always | no_log |  |
| empty | snapshot | no_log | no_log | restore |
| empty | snapshot | empty | empty | restore |
| empty | snapshot | running | running | restore |
| empty | snapshot | answered | answered | restore |
| empty | snapshot | always | stopped | restore |
| empty | delta | selected | empty | append |
| empty | delta | always | empty |  |
| empty | tab | valid_tab | empty | set_tab |
| empty | tab | always | empty |  |
| empty | inspect | has_question | empty | inspect |
| empty | inspect | always | empty |  |
| empty | close_inspector | always | empty | close_inspector |
| empty | open_picker | can_open_picker | empty | open_picker |
| empty | open_picker | always | empty |  |
| empty | enter_picker | can_open_picker | empty | set_origin, open_picker |
| empty | enter_picker | always | empty |  |
| empty | cancel_picker | external_picker | empty | cancel_picker, return_to_origin |
| empty | cancel_picker | picker_open | empty | cancel_picker |
| empty | cancel_picker | always | empty |  |
| empty | follow_up | can_follow_up | empty | open_picker, follow_up |
| empty | follow_up | always | empty |  |
| empty | choose_question | valid_choice | empty | choose_question |
| empty | choose_question | always | empty |  |
| running | snapshot | no_log | no_log | restore |
| running | snapshot | empty | empty | restore |
| running | snapshot | running | running | restore |
| running | snapshot | answered | answered | restore |
| running | snapshot | always | stopped | restore |
| running | delta | selected | running | append |
| running | delta | always | running |  |
| running | tab | valid_tab | running | set_tab |
| running | tab | always | running |  |
| running | inspect | has_question | running | inspect |
| running | inspect | always | running |  |
| running | close_inspector | always | running | close_inspector |
| running | open_picker | can_open_picker | running | open_picker |
| running | open_picker | always | running |  |
| running | enter_picker | can_open_picker | running | set_origin, open_picker |
| running | enter_picker | always | running |  |
| running | cancel_picker | external_picker | running | cancel_picker, return_to_origin |
| running | cancel_picker | picker_open | running | cancel_picker |
| running | cancel_picker | always | running |  |
| running | follow_up | can_follow_up | running | open_picker, follow_up |
| running | follow_up | always | running |  |
| running | choose_question | valid_choice | running | choose_question |
| running | choose_question | always | running |  |
| answered | snapshot | no_log | no_log | restore |
| answered | snapshot | empty | empty | restore |
| answered | snapshot | running | running | restore |
| answered | snapshot | answered | answered | restore |
| answered | snapshot | always | stopped | restore |
| answered | delta | selected | answered | append |
| answered | delta | always | answered |  |
| answered | tab | valid_tab | answered | set_tab |
| answered | tab | always | answered |  |
| answered | inspect | has_question | answered | inspect |
| answered | inspect | always | answered |  |
| answered | close_inspector | always | answered | close_inspector |
| answered | open_picker | can_open_picker | answered | open_picker |
| answered | open_picker | always | answered |  |
| answered | enter_picker | can_open_picker | answered | set_origin, open_picker |
| answered | enter_picker | always | answered |  |
| answered | cancel_picker | external_picker | answered | cancel_picker, return_to_origin |
| answered | cancel_picker | picker_open | answered | cancel_picker |
| answered | cancel_picker | always | answered |  |
| answered | follow_up | can_follow_up | answered | open_picker, follow_up |
| answered | follow_up | always | answered |  |
| answered | choose_question | valid_choice | answered | choose_question |
| answered | choose_question | always | answered |  |
| stopped | snapshot | no_log | no_log | restore |
| stopped | snapshot | empty | empty | restore |
| stopped | snapshot | running | running | restore |
| stopped | snapshot | answered | answered | restore |
| stopped | snapshot | always | stopped | restore |
| stopped | delta | selected | stopped | append |
| stopped | delta | always | stopped |  |
| stopped | tab | valid_tab | stopped | set_tab |
| stopped | tab | always | stopped |  |
| stopped | inspect | has_question | stopped | inspect |
| stopped | inspect | always | stopped |  |
| stopped | close_inspector | always | stopped | close_inspector |
| stopped | open_picker | can_open_picker | stopped | open_picker |
| stopped | open_picker | always | stopped |  |
| stopped | enter_picker | can_open_picker | stopped | set_origin, open_picker |
| stopped | enter_picker | always | stopped |  |
| stopped | cancel_picker | external_picker | stopped | cancel_picker, return_to_origin |
| stopped | cancel_picker | picker_open | stopped | cancel_picker |
| stopped | cancel_picker | always | stopped |  |
| stopped | follow_up | can_follow_up | stopped | open_picker, follow_up |
| stopped | follow_up | always | stopped |  |
| stopped | choose_question | valid_choice | stopped | choose_question |
| stopped | choose_question | always | stopped |  |
