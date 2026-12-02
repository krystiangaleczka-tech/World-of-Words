---
id: T-0498
title: Announce the next island at the end of the current island
epic: E14
type: feat
area: level.flow
risk: low
executor: sol
think: low
ui: med
status: review
depends_on: [T-0497]
touch:
  - game/services/nav.gd
  - game/services/nav/offline_campaign.gd
  - game/features/level/complete_ui.gd
  - game/locale/level.csv
  - docs/qa/T-0493/verify.gd
  - docs/qa/T-0498/**
revision: 1
---

## Goal

Recognize the transition to another island when its predecessor is completed.

## Behavior

- On the final slot of an island with a successor, use the existing committed completion presentation to announce the name of the unlocked island. Continue uses the existing route and rewards. Ordinary slots and the final campaign slot have no unlock caption.
- Reuse a catalog caption (R-UI-1 and R-UI-2), theme tokens (R-UI-3) and translation keys (R-UI-4). Use the generated theme as provided (R-UI-5) and capture the runtime (R-UI-6).

## Verification

Check the absence of an early or ordinary-level announcement, then complete Level 25 and check the unlock caption derives from the actual next island.
