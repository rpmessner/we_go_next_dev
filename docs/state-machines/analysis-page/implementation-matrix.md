| From | Event | Guard | To | Effects |
|---|---|---|---|---|
| no_log | snapshot | no_log | no_log | restore |
| no_log | snapshot | empty | empty | restore |
| no_log | snapshot | running | running | restore |
| no_log | snapshot | answered | answered | restore |
| no_log | snapshot | always | stopped | restore |
| no_log | delta | selected | no_log | append |
| no_log | delta | always | no_log |  |
| empty | snapshot | no_log | no_log | restore |
| empty | snapshot | empty | empty | restore |
| empty | snapshot | running | running | restore |
| empty | snapshot | answered | answered | restore |
| empty | snapshot | always | stopped | restore |
| empty | delta | selected | empty | append |
| empty | delta | always | empty |  |
| running | snapshot | no_log | no_log | restore |
| running | snapshot | empty | empty | restore |
| running | snapshot | running | running | restore |
| running | snapshot | answered | answered | restore |
| running | snapshot | always | stopped | restore |
| running | delta | selected | running | append |
| running | delta | always | running |  |
| answered | snapshot | no_log | no_log | restore |
| answered | snapshot | empty | empty | restore |
| answered | snapshot | running | running | restore |
| answered | snapshot | answered | answered | restore |
| answered | snapshot | always | stopped | restore |
| answered | delta | selected | answered | append |
| answered | delta | always | answered |  |
| stopped | snapshot | no_log | no_log | restore |
| stopped | snapshot | empty | empty | restore |
| stopped | snapshot | running | running | restore |
| stopped | snapshot | answered | answered | restore |
| stopped | snapshot | always | stopped | restore |
| stopped | delta | selected | stopped | append |
| stopped | delta | always | stopped |  |
