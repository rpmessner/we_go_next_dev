---
id: we-cqa.14
title: "Analysis answers: render Markdown, keep citations clickable"
type: bug
status: closed
priority: 1
parent: we-cqa
blocked_by: []
related: []
supersedes: []
discovered_from: null
labels: []
created: 2026-11-01
closed: 2026-11-01
close_reason: "Merged d19aac1 (earmark_parser 1.4.46). Dev: saved Sszorak pull 5 Claude answer renders headings, bold, nested ordered/unordered lists, with citations clickable inside list items (screenshot). Suite 626/0."
---

Found on dev (2026-11-01) viewing the saved Sszorak pull 5 answer: the Answer tab shows model Markdown raw (**bold**, numbered lists, "- " bullets, headings) because answers render as escaped pre-wrapped text split around citation tokens.

Acceptance:
- [ ] Answers (final and streaming) render Markdown safely: headings, emphasis, ordered/unordered lists, inline code, paragraphs; raw HTML in model output is never rendered.
- [ ] Inline citations like [Sszorak pull 5, 2:35, wipe_cause] stay clickable evidence buttons wherever they appear (inside list items, bold, etc.).
- [ ] Streaming partial Markdown never breaks the page (unclosed emphasis/list renders as text until complete).
- [ ] LiveView tests on the real saved answer shape; screenshots desktop and 390px.
