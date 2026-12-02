---
id: T-0495
title: Show completed levels on the current island
epic: E14
type: feat
area: features.home
risk: low
executor: sol
think: low
ui: med
status: review
depends_on: [T-0494]
touch:
  - game/features/home/island_home.gd
  - game/locale/home.csv
  - docs/qa/T-0493/verify.gd
  - docs/qa/T-0495/**
revision: 1
---

## Goal

Show how much of the active island the player has completed.

## Behavior

- Replace its generic current-level caption with completed slots and the island length. Read the committed resume slot, which advances after successful completion. Keep the existing captions for locked and completed islands.
- Use the existing caption (R-UI-1 and R-UI-2), theme tokens (R-UI-3) and translation keys (R-UI-4). Use the generated theme as provided (R-UI-5) and capture the runtime (R-UI-6).

## Verification

Check zero of 25 on first launch, one of 25 on restart after a solve, and the longer island length after level 100.
