---
id: T-0496
title: Return to the current island from any map page
epic: E14
type: feat
area: features.home
risk: low
executor: sol
think: low
ui: med
status: review
depends_on: [T-0495]
touch:
  - game/features/home/island_home.gd
  - game/locale/home.csv
  - docs/qa/T-0493/verify.gd
  - docs/qa/T-0496/**
revision: 1
---

## Goal

Give players who browse the map a direct way to return to the island they are playing.

## Behavior

- On a page away from the saved slot, offer a translated My island button. Return to the original page directly when pressed and hide the button there. Play still uses the saved slot.
- Reuse a catalog TextButton (R-UI-1 and R-UI-2), theme tokens (R-UI-3), and translated copy (R-UI-4). Use the generated theme as provided (R-UI-5) and capture the runtime (R-UI-6).

## Verification

Browse the opening and final pages, return with the shortcut, and verify Play still resumes the saved slot.
