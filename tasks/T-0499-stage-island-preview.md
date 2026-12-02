---
id: T-0499
title: Stage the ranked island preview from a verified campaign
epic: E14
type: infra
area: tools
risk: low
executor: sol
think: low
ui: none
status: review
depends_on: [T-0498]
touch:
  - tools/stage_island_qa.py
  - tools/tests/test_stage_island_qa.py
  - docs/qa/T-0493/README.md
  - docs/qa/T-0499/**
revision: 1
---

## Goal

Make the same ranked preview reproducible from the generated campaign and the repository artwork.

## Behavior

- Accept the ranked Polish campaign directory and a fresh output directory. Verify the catalog-pinned QA manifest, listed packs and required artwork against their digests. Stage a disposable game project and the existing Android debug builder.
- Keep tracked content and existing output directories intact. A failed operation must leave no partial project at the requested destination.

## Verification

Cover success, a corrupted pack or image and a destination created before or during staging. Build a disposable project from the regenerated 10,000-level pack and exercise the real game with its artwork.
