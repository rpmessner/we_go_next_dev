---
{
  "id": "we-q-9add82fe2bf73e84",
  "ticket": "we-u3s",
  "title": "Bring the main checkout level with origin/main",
  "kind": "confirm",
  "options": [],
  "recommendation": "yes",
  "asked_by": {
    "name": "we_go_next_dev",
    "address": "t17q"
  },
  "status": "answered",
  "created": "2026-12-14T02:46:43.177676958Z",
  "answered": "2026-12-14T02:47:26.590711068Z",
  "answer": "accept"
}
---

PR 16 is on origin/main, but the main checkout still holds the same files as staged or working copies, and the shell guard refuses me the index cleanup. In ~/dev/games/wow-addons/we_go_next_dev run: git reset origin/main   (mixed reset: moves main and the index, leaves every working file alone). Expected: git status shows only questions/we-q-3d3ae33c029b6313.md modified (its withdrawal). Accept means done.

## Evidence

## History
- {"at":"2026-12-14T02:47:26.590711068Z","action":"accept"}
