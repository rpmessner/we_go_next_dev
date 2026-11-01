| From | Event | Guard | To | Effects |
|---|---|---|---|---|
| closed | snapshot | closed | closed | restore |
| closed | snapshot | empty | empty | restore |
| closed | snapshot | running | running | restore |
| closed | snapshot | answered | answered | restore |
| closed | snapshot | always | stopped | restore |
| closed | delta | selected | closed | append |
| closed | delta | always | closed |  |
| empty | snapshot | closed | closed | restore |
| empty | snapshot | empty | empty | restore |
| empty | snapshot | running | running | restore |
| empty | snapshot | answered | answered | restore |
| empty | snapshot | always | stopped | restore |
| empty | delta | selected | empty | append |
| empty | delta | always | empty |  |
| running | snapshot | closed | closed | restore |
| running | snapshot | empty | empty | restore |
| running | snapshot | running | running | restore |
| running | snapshot | answered | answered | restore |
| running | snapshot | always | stopped | restore |
| running | delta | selected | running | append |
| running | delta | always | running |  |
| answered | snapshot | closed | closed | restore |
| answered | snapshot | empty | empty | restore |
| answered | snapshot | running | running | restore |
| answered | snapshot | answered | answered | restore |
| answered | snapshot | always | stopped | restore |
| answered | delta | selected | answered | append |
| answered | delta | always | answered |  |
| stopped | snapshot | closed | closed | restore |
| stopped | snapshot | empty | empty | restore |
| stopped | snapshot | running | running | restore |
| stopped | snapshot | answered | answered | restore |
| stopped | snapshot | always | stopped | restore |
| stopped | delta | selected | stopped | append |
| stopped | delta | always | stopped |  |
