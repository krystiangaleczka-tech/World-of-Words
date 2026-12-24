# 0012 — SGJP validity for the island campaign until the SJP.PL cross-check

- Status: **proposed** (T-0500, 2026-12-25). Chris accepts or rejects it with the pull request.
- Supersedes for slots 16–400 and the daily pool: decision 0008, point 1 (word validity).

## Decision
1. Words of the island campaign come from **SGJP through Morfeusz 2** (BSD-2-Clause) and are ranked by
   **KWJP100 ARF** (CC BY 4.0). Both sources are already credited in Settings > Licences.
2. A word that can be formed from one of the 65 P1 wheels keeps the **SJP.PL** answer recorded there.
3. The evidence file states this openly: `supplement.status` is `pending-sjp-cross-check`.
4. Before a store release someone with access to sjp.pl runs the T-0121 ingest and checks every
   `level_ok` and `bonus_ok` word. Words missing from SJP.PL are removed or accepted one by one.

## Why
- The environment that produced the levels could not reach sjp.pl, and no committed file contains the
  SJP.PL list.
- On the P1 wheels the method agreed with SJP.PL on 1,170 of its 1,213 words, and no crossword answer
  contradicted SJP.PL.

## Consequences
- Some correct but rare bonus words may be missing, so a player can see "× Brak na liście" for a word
  that SJP.PL accepts. It never blocks a level.
- `pipeline/content-inputs/pl-islands.json` is the reviewed input; packs are never edited by hand.
