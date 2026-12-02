---
id: T-0497
title: Show the island and local level position during play
epic: E14
type: feat
area: level.hud
risk: low
executor: sol
think: low
ui: med
status: review
depends_on: [T-0496]
touch:
  - game/services/content/campaign_islands.gd
  - game/services/nav.gd
  - game/services/nav/offline_campaign.gd
  - game/features/level/p2_hud.gd
  - game/locale/level.csv
  - docs/qa/T-0493/verify.gd
  - docs/qa/T-0497/**
revision: 1
---

## Goal

Give the global level number local island context.

## Behavior

- On a playable island level, show its translated island name and local position as a fraction. The existing top bar shows the global level number. Stock content retains the stock HUD.
- Reuse a catalog caption (R-UI-1 and R-UI-2), theme tokens (R-UI-3) and translation keys (R-UI-4). Use the generated theme as provided (R-UI-5) and capture the runtime (R-UI-6).

## Verification

Check 1 / 25 on Level 1, 25 / 25 on Level 25 and 1 / 50 on Level 101. Check the existing stock composition suite with the optional artwork absent.
