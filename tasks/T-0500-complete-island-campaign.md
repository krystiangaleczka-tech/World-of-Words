---
id: T-0500
title: Complete the island game - campaign, daily puzzle, album, look and sound
epic: E14
type: feat
area: features.home
risk: high
executor: human
think: high
ui: high
status: review
depends_on: [T-0499]
touch:
  - AGENTS.md
  - docs/**
  - game/**
  - pipeline/**
  - tasks/T-0500-complete-island-campaign.md
  - tools/**
revision: 1
---

## Goal

Executor note: OPUS row, done by Claude in a session started by Chris. Requested directly by the
owner: finish the game so that it looks great and is complete. This task
replaces the staged preview of T-0493…T-0499 with shipped content and artwork.

## Behavior

- Campaign: 400 crosswords on 16 islands in 4 regions; slots 1–15 stay authored. Every island has its
  own painting, time of day, accent colour and postcard with 5 pieces.
- Map: a scrolling sky with floating islands, the route, coins, settings and a dock with the album,
  Play and the daily puzzle. A clean install starts directly in level 1.
- Daily puzzle from slot 15: 366 puzzles, monthly calendar, streak and weekly shields (decision 0003).
  One reward per day. It never changes the campaign.
- Album of all postcards, location texts, a completion card, confetti, sparks and a finished state
  after level 400.
- New sound set, a music loop, pentatonic letter notes, app icon and splash.
- Without a store or ad provider no dead button is shown: coins open a list of ways to earn them.
- Fixes the layout loop that crashed the game when the round bonus meter was full.

## Removed

- `tools/stage_island_qa.py` with its test, `game/features/level/campaign_background.gd` and
  `tools/generate_placeholder_audio.py`: replaced by shipped content, `LivingBackdrop` and
  `tools/generate_audio.py`.

## Verification

`make check`; `tools/android_debug_build.py` including the packaged boot smoke test; an automated
playthrough of levels 1–31 and 396–400; screenshots in `docs/qa/T-0500/`.

## Left for the owner

- Accept decisions 0012 and 0013; run the SJP.PL cross-check before a store release.
- Real ads, purchases, signing and store pages need the owner's accounts.
