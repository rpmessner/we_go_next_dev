| From | Event | Guard | To | Effects |
|---|---|---|---|---|
| empty | refresh | unread | empty | read_head |
| empty | refresh | full | stable | store |
| empty | refresh | nonempty | provisional | store |
| empty | refresh | always | empty | store |
| provisional | refresh | unread | provisional | read_head |
| provisional | refresh | full | stable | store |
| provisional | refresh | nonempty | provisional | store |
| provisional | refresh | always | empty | store |
| stable | refresh | always | stable |  |
| legacy | refresh | always | legacy |  |
| empty | archive | always | empty | weak_match |
| provisional | archive | always | provisional | compare_prefix |
| stable | archive | always | stable | compare_head |
| legacy | archive | always | legacy | compare_head |
