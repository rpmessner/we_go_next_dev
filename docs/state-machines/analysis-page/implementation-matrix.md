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
