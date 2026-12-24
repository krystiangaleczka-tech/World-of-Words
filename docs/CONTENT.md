# CONTENT.md — content pipeline and level data

- Status: v0 (T-0008, 2026-10-02). Opus second opinion on the schema and slot policy in T-0010; Chris
  approves with docs v1 (T-0011). Sections marked *(P2)* or *(P3)* are direction, refined when their
  epic is planned.
- Owns: pipeline stages and artifacts, word tiers and overrides, the level, pack and manifest formats,
  the released-slot policy, the difficulty curve, validation, QA sampling, determinism.
- Sources: design pass `09-content-pipeline.md`; decisions 0002 (content in packs, no runtime
  dictionary), 0004 (Polish word rules), 0005 (PL → EN → DE).

## Principles

1. **Word validity comes only from the licensed source plus Chris's overrides** (FR-CONT-05). An LLM
   never decides whether something is a word.
2. **No model is required for production classification**. P2 uses pinned lexical/frequency evidence
   and explicit human review. A model, if ever separately authorized, may suggest sensitivity,
   familiarity or topic but never decide validity or certify safety.
3. **Deterministic** (FR-CONT-06, NFR-14): the same inputs and pipeline version produce byte-identical
   packs.
4. **Stages with artifacts.** Each stage reads the previous stage's artifact and writes its own; a build
   can start from any stage.
5. **Released slots are immutable** in letters, grid and level words. Bonus lists may change
   ([Slot policy](#slot-policy)).
6. **The game only reads the output** (decision 0002). Every word rule lives here and in the pipeline.

## Repository layout

```
pipeline/
  src/wordgame_pipeline/<stage>/   one package per stage (ARCHITECTURE.md#areas: pipeline.<stage>)
  tests/<stage>/
  schema/                          level, pack, manifest, daily calendar JSON Schemas (hotspot)
  config/<lang>.yaml               alphabet, length limits, tier rules per language
  config/curve.yaml                difficulty curve; config/scoring.yaml  feature weights
  overrides/<lang>.csv             Chris's word decisions (highest priority)
  handmade/<lang>/*.yaml           hand-made levels (onboarding, landmarks)
  reviews/<lang>/                  explicit human lexical review evidence (committed when approved)
  locks/<lang>.lock.json           released-slot lock file (committed)
  sources/                         download scripts + checksums (raw data is not committed)
  build/<lang>/<NN-stage>/         intermediate artifacts (git-ignored)
game/content/<lang>/               final output: manifest.json, packs/*.json (committed, generated)
```

- Command line: `wg build --lang pl [--from <stage>] [--to <stage>]` (T-0120).
- `make content-validate` validates `game/content/` against the schemas and the lock file.

## Stages and artifacts

| # | Stage (area) | Does | Automatic check | Human |
|---|---|---|---|---|
| 1 | ingest (`pipeline.ingest`) | Download sources, verify checksum | checksum, entry count | licence, once per source |
| 2 | normalize (`pipeline.ingest`) | NFC, uppercase, language alphabet, length 3..N, drop proper nouns and abbreviations | per-language rule tests | — |
| 3 | annotate (`pipeline.annotate`) | Lemma, part of speech, inflection flag, frequency | coverage (share with frequency) | — |
| 4 | classify (`pipeline.classify`) *(P2)* | Deterministic, source-backed lexical uncertainty/review queue; no LLM/API | provenance, stable flags, no inferred approval | unresolved level-word candidates and flagged records |
| 5 | tiers (`pipeline.tiers`) | `level_ok` / `bonus_ok` / `banned` from rules + overrides (+ suggestions from P2) | tier distribution diff vs previous build | `overrides/<lang>.csv` |
| 6 | candidates (`pipeline.candidates`) | Seed word → letter multiset → every formable word (anagram index); hand-made YAML input | ≥ minimum `level_ok` words | — |
| 7 | grid (`pipeline.grid`) | Crossword layout: greedy with backtracking, many seeds, best layout | grid invariants (below) | — |
| 8 | scoring (`pipeline.scoring`) *(P2)* | Difficulty from features × weights | score distribution | calibration with telemetry (P3) |
| 9 | validate (`pipeline.validate`) | [Hard validation](#hard-validation); a failure rejects the level | — | — |
| 10 | dedupe (`pipeline.dedupe`) *(P2)* | Same multiset; word-set Jaccard; seed-word spacing K | thresholds in config | — |
| 11 | sequence (`pipeline.sequence`) *(P2)* | Fit levels to the [curve](#curve); landmarks, breathers, onboarding, locations | deviation from curve | curve chart review |
| 12 | qa (`pipeline.qa`) *(P2)* | Report: stats, histograms, weirdest level words, offline review flags | — | [QA sampling](#qa-sampling) |
| 13 | export (`pipeline.export`) | Packs + manifest into `game/content/<lang>/`; lock check | schema, lock file, byte-identical rebuild | `content` PR review |

In P1 the pipeline runs stages 1–3, 5–7, 9 and 13. Levels are ordered by letter count, with no scoring,
dedupe or AI (T-0120 … T-0131).

## P1 repetition spacing

Chris requested on 2026-10-09 that crossword words may recur only at a slot
distance of at least 100 (for example, slots 1 and 101). Recurrence is optional;
a word need never return. This applies to every crossword word, not only the
seed word. Bonus lists do not count as crossword occurrences. Subsequent P1
sequencing and export work must enforce this policy before shipping packs.

## Word tiers

Every normalized word gets exactly one tier:

| Tier | Meaning | Allowed as |
|---|---|---|
| `level_ok` | Common, inoffensive, known to an average adult; base form or very frequent inflection | level word or bonus word |
| `bonus_ok` | Valid form from the source, not offensive, not `level_ok` (rarer words, inflected forms) | bonus word only |
| `banned` | Vulgar, offensive, proper noun, abbreviation, outside the alphabet, or banned by Chris | nothing: the game treats it as INVALID |

- **Precedence:** `overrides/<lang>.csv` > rules in `config/<lang>.yaml` > AI suggestion. The AI
  suggestion can only move a word toward a stricter tier (`level_ok` → `bonus_ok` → `banned`), or flag
  it for review; it never makes a word valid.
- **Polish rules** (decision 0004):
  - 32-letter alphabet, with diacritics as separate letters;
  - words with Q, V or X are excluded;
  - minimum length 3;
  - level words are base forms plus very frequent inflections;
  - every valid, non-banned form is a bonus word;
  - no proper nouns or abbreviations;
  - vulgar words are `banned`.
- EN and DE need their own rules decision before their pipeline runs (decision 0005).

### Overrides
`pipeline/overrides/<lang>.csv`, one row per decision, in UTF-8. The pipeline sorts it by `word` on
read, so the order of rows does not matter.

```csv
word,tier,reason,date,by
KOT,level_ok,common animal,2026-10-20,chris
GÓWNO,banned,vulgar,2026-10-20,chris
```
- `tier` is one of the three tiers.
- `reason` is required.
- Overrides are the history of dictionary decisions and are never deleted. A newer row for the same word
  wins.

### Classification *(P2)*
The production path is **offline, zero AI/API cost** (owner decision 2026-10-29, T-0296).
Use pinned dictionary, morphology and frequency records with existing rules and
`overrides/<lang>.csv` as the sole word-eligibility authority. Generate a
deterministic queue of unresolved candidates with exact evidence and reason codes;
do not invent familiarity, safety, topic or semantic approval. The reviewed-human
catalog (`wordgame_pipeline/familiarity.py`) records explicit judgments only.
A high frequency or unflagged entry is not a proof of suitability.

The T-0296 queue is an **editorial input**, not a `level_ok` promotion or
`banned` verdict. T-0297 respects existing tier/override precedence, T-0304
records Chris's manual decisions, and T-0305/T-0306/T-0307 remain required for
hand-made onboarding, actual 200-slot export and playtest. P1 stage selection,
shipped 65 levels and released-slot locking are unchanged. No token spend,
AI model, API key, external call, repository privacy upgrade or automated
"agreement" claim is part of this plan. Historical T-0031 experimentation does
not block production lexical review; FUN/device/release gates still apply.

## Hand-made levels

Onboarding levels and landmarks are written by hand and processed like any other level, skipping the
candidates stage. The pipeline builds the grid, validates and exports.

```yaml
# pipeline/handmade/pl/onboarding.yaml
- slot: 1
  letters: [K, O, T]
  words: [KOT]              # level words; the grid is built by the pipeline
- slot: 5
  letters: [D, O, M, A]
  words: [DOM, MODA]
  expect_bonus: [ODA]       # validation fails if this word is not in the generated bonus list
```
- Letters must form every listed word. The bonus list is always generated from the tiers, never typed
  by hand.
- `grid:` with explicit coordinates is optional, for a landmark whose layout matters.

### P1 candidate artifact

The candidates stage imports handmade YAML while bypassing automatic seed discovery for
those entries. `automatic` contains one wheel per canonical sorted letter multiset,
its stable `pl-auto-<signature>` candidate ID, sorted seeds, and complete `level_ok` /
`bonus_ok` pools. The grid stage selects crossword words; remaining eligible words
become bonus words. These are intermediate IDs, not exported level IDs.

`handmade` contains slot, letters, selected words, complete bonus, expected bonus and
optional `grid` placements (`[{w: KOT, x: 0, y: 0, dir: h}]`). Geometry is checked by
subsequent grid/validation stages. Import rejects duplicate keys/slots, aliases,
custom tags and multiple YAML documents. Source pins, rule/override hashes and a
hash of sorted handmade paths plus exact bytes are carried into the artifact.
Candidate pools can overlap; sequencing/export enforces the 100-slot repetition policy.

### P1 grid artifact

The grid stage keeps automatic and handmade collections separate. Each result has
letters, selected words, canonical word placements, `grid: {w, h}`, complete bonus
and a stable SHA256-derived search seed. Automatic entries retain candidate_id;
handmade entries retain slot and expected bonus. Coordinates start at zero and
landscape layouts transpose to portrait (height >= width). Single-word wheels
are valid intermediate candidates; sequencing applies slot balance later.

Search starts greedily and explores bounded backtracking across four seeded
restarts: 128 nodes per restart, three placement branches, up to 16 considered
words and six selected words. These are offline search budgets, recorded in the
artifact, not slot balance. The best result maximizes words, then crossings, then
minimizes area with canonical tie breaking. Unselected eligible words become bonuses.
Handmade generation requires every specified word; explicit placements undergo
the same geometry checks. Invalid/unplaceable handmade entries fail without
replacing the previous artifact. Search budget failure does not prove geometric
impossibility. Final validation/export and 100-slot spacing remain later stages.

## Level schema

One level is a JSON object. The schema lives in `pipeline/schema/level.schema.json` (T-0040) and is
checked by the pipeline and by CI. `schema_version` sits on the pack, not on each level.

```json
{
  "id": "pl-c-000128",
  "slot": 128,
  "letters": ["D", "O", "M", "A", "K"],
  "words": [
    { "w": "DOM",  "x": 0, "y": 0, "dir": "h" },
    { "w": "MODA", "x": 2, "y": 0, "dir": "v" }
  ],
  "bonus": ["DAM", "KOD", "ODA"],
  "grid": { "w": 3, "h": 4 },
  "difficulty": 18.4,
  "landmark": false,
  "source": "generated",
  "seed": 9137442,
  "pipeline": "0.7.0"
}
```

| Field | Type | Rule |
|---|---|---|
| `id` | string | `<lang>-<kind>-<NNNNNN>`; kind `c` campaign, `d` daily. Unique per language, never reused. |
| `slot` | int ≥ 1 | Campaign slot. Absent in daily levels. |
| `letters` | array of 1-character strings | Wheel tiles in their initial order; 3–7 letters, landmarks up to 8 (FR-WHEEL-09). Uppercase, from the language alphabet. Repeats are allowed (tiles are addressed by index, FR-CORE-03). |
| `words` | array of `{w, x, y, dir}` | Level words. `x`, `y` are the zero-based cell of the first letter; `dir` is `h` (right) or `v` (down). Order = the tie-break order used by `GAME_DESIGN.md#hints`. |
| `bonus` | array of strings, sorted | Complete bonus list: every `level_ok`/`bonus_ok` word of length ≥ 3 formable from `letters`, minus `words` (decision 0002). May be empty. |
| `grid` | `{w, h}` | Bounding box; at most 10 × 10; portrait-friendly aspect (see [Hard validation](#hard-validation)). |
| `difficulty` | number | Score from stage 8; `0` in P1. |
| `landmark` | bool | Hand-made larger level ([curve](#curve)). |
| `source` | `generated` \| `handmade` | Where the letters and words came from. |
| `seed` | int | Seed that produced the grid (and letters, for generated levels). |
| `pipeline` | string | Pipeline version (semver) that built the level. |

The game reads only `id`, `slot`, `letters`, `words`, `bonus` and `grid`. All other fields are for
traceability and QA (NFR-14).

### Packs
- `game/content/<lang>/packs/c-0001-0100.json`: campaign slots 1–100. The daily pool is
  one pack, `d-0001-0366.json`.
- File shape: `{ "schema_version": 1, "lang": "pl", "kind": "campaign", "levels": [ ... ] }`, levels
  sorted by slot.
- About 100 levels per pack (FR-CONT-01).

## Manifest

`game/content/<lang>/manifest.json`, schema `pipeline/schema/manifest.schema.json`.

```json
{
  "schema_version": 1,
  "lang": "pl",
  "content_version": 3,
  "pipeline": "0.7.0",
  "slots": 200,
  "packs": [
    { "file": "packs/c-0001-0100.json", "kind": "campaign", "first": 1, "last": 100, "sha256": "…" },
    { "file": "packs/c-0101-0200.json", "kind": "campaign", "first": 101, "last": 200, "sha256": "…" }
  ],
  "regions":   [ { "id": "r01", "name_key": "journey.region.r01", "first": 1, "last": 200 } ],
  "locations": [ { "id": "r01-l01", "region": "r01", "name_key": "journey.location.r01_l01",
                   "first": 1, "last": 48, "postcard": "postcards/r01-l01.webp" } ],
  "landmarks": [],
  "daily": { "file": "packs/d-0001-0366.json", "count": 366, "sha256": "…" }
}
```
- `content_version` is an int that rises by 1 on every content export of that language. It goes into
  analytics events and crash reports (FR-ANL-03).
- `regions`, `locations` and `landmarks` arrive with manifest 1.1 (T-0302, P2). In P1 they are absent,
  and the game treats the whole campaign as one location.
- Locations cover every slot from 1 to `slots` with no gaps and no overlaps (FR-PROG-03). Each holds about
  20–50 levels.
- `daily` points to the one daily pack with its level count and hash, or is `null` when a language ships
  no daily pool.
- The game checks pack hashes in debug builds and CI only. A mismatch is a build error, never a runtime
  decision.

## Slot policy

- A slot is **released** when a build containing it reaches a Play open-testing or production track, or
  the App Store. Internal, closed-testing and TestFlight builds do not release slots: their testers keep
  progress by slot number only and may meet changed levels (T-0010 F1, Chris 2026-10-02).
- The **lock file** `pipeline/locks/<lang>.lock.json` maps each released slot to a hash of its
  `letters`, `words` (with coordinates) and `grid`. The export command updates it when a release is cut
  (T-0302).
- Hard validation fails if a released slot's locked fields differ from the lock file (FR-CONT-03).
- **Allowed for a released slot:**
  - a changed `bonus` list, after a dictionary repair (FR-CONT-04);
  - changed `difficulty`, `seed` and `pipeline` metadata.
- **Not allowed:** removing, renumbering or reordering released slots. New content only appends slots.
- A released level found to be broken is fixed in place only in its bonus list. Anything else needs an
  override with Chris's explicit approval in the `content` PR.
- Saves stay valid across bonus-list changes: progress refers to slots and found level words, and counted
  bonus words stay counted (`GAME_DESIGN.md#bonus-chest`).

## Curve

The difficulty curve exists only in the pipeline. The game plays slot after slot (design pass 03 §6).

- **P1:** levels are ordered by letter count only.
- **Score** *(P2)*: features × weights from `config/scoring.yaml`. The features are letter count, word
  count and lengths, word frequency, anagram count, grid topology and intersections.
- **Target curve** (`config/curve.yaml`, P2):
  - a rising base trend per region;
  - a saw-tooth wave (period about 5);
  - spikes on landmark slots;
  - an easier breather slot right after each landmark.
- **Onboarding:** slots 1–15 are hand-made and outside the curve (`GAME_DESIGN.md#onboarding`).
- **Landmarks** *(P3)*: hand-made and up to 8 letters, at slots the sequence stage assigns and the
  manifest lists (FR-META-07).
- **Calibration** *(P3)*: per-slot telemetry (time, hints, abandons, FR-ANL-06) fits the
  `scoring.yaml` weights (T-0453). Unreleased slots are re-sequenced; released slots never move.

## Hard validation

A level that breaks any rule is rejected. Design pass 09 §4, `pipeline.validate`, `risk: high`.

1. Every level word and bonus word can be formed from `letters` (each tile used at most once).
2. Every level word is `level_ok`; every bonus word is `bonus_ok` or `level_ok`; no word is `banned`.
3. **Bonus completeness:** `bonus` = all `level_ok`/`bonus_ok` words of length ≥ 3 formable from `letters`,
   minus `words`.
4. The grid:
   - is connected;
   - holds each level word exactly once;
   - is at most 10 × 10;
   - fits `Layout.CELL_MIN` on the COMPACT layout with `Layout.GRID_MIN_RATIO`
     (`DESIGN.md#level-screen-geometry`) from P2.
5. No accidental strings: side-by-side letters form only intended words.
6. Letter count and word count are in range for the slot; from P2, difficulty is within the target
   window.
7. The schema is valid; only characters of the language alphabet appear.
8. No duplicates across the campaign and the daily pool: no identical letter multiset, and no word set
   above the Jaccard threshold *(P2)*.
9. Released slots are unchanged per the lock file ([Slot policy](#slot-policy)).

Hand-made levels go through the same rules; a hand-made level that fails is fixed by hand, not
overridden.

## QA sampling

| Content | Played in the debug review mode by Chris |
|---|---|
| P1 levels (30–50) | 100 % (T-0140) |
| First ~100 campaign levels, all landmarks, onboarding | 100 % |
| Everything else | ~5 % random sample + every level the QA report flags |
| Daily pool | the QA report + ~5 % sample; all holiday-themed puzzles |

Flags become overrides or hand-made fixes, then a rebuild. The QA report goes into the `content` PR.

## Determinism

- Seed of a generated level = `hash(lang, pipeline_version, candidate_index)`. No other randomness;
  every random choice uses an RNG seeded from it.
- Output JSON uses UTF-8, sorted keys, no whitespace variance and fixed float formatting
  (one decimal for `difficulty`). It carries no timestamps, absolute paths or machine names.
- Inputs are pinned by checksum (sources), committed files (overrides, cache, handmade, configs) and the
  pipeline version.
- CI rebuilds the content from the committed inputs and fails if the output differs by one byte
  (T-0127). The heavy production build may run only on `content` PRs (T-0408).

## Daily pool *(P3)*

- Generated as a separate pool in the same level format. It has no duplicates against the campaign or
  itself (FR-CONT-08).
- The puzzle for a day key is `days since 1970-01-01 mod count + 1` (T-0500). Every player of a language
  gets the same puzzle and a pool of 366 repeats only after a year. No calendar file is needed; a later
  calendar with themed days would take precedence over this rule.

## Island campaign

- `pipeline/content-inputs/<lang>-islands.json` holds the reviewed layouts after the 15 authored
  onboarding slots, the daily pool and the tiered word list. `python -m wordgame_pipeline.islands`
  exports packs, manifest and evidence from it; the result is byte-identical on every run.
- Every island has 25 slots. Wheel size follows a saw-tooth curve: each island starts a little easier
  than the previous one ended.
- The P1 editorial tools (review packet, familiarity report, P1 rebuild) describe the older 65-slot
  campaign. Their tests run on the frozen copy in `pipeline/tests/fixtures/p1`.

## Dictionary repair loop *(P3)*

```
invalid_word_submitted (aggregated) ─► frequent strings ─► check against the source
   ├─ in the source but banned or filtered ─► review queue ─► override ─► new bonus lists
   └─ not in the source ─► candidate for addition (Chris decides) ─► override
level_complete / hint_used / time per slot ─► real difficulty ─► scoring.yaml calibration
```
A repair changes only bonus lists of released slots, so saves stay valid (T-0454).

## Sources and licences

Pending spike S3a (T-0030), decided by Chris in decision `NNNN-pl-word-sources` (Q11).
- **PL candidates:** the SJP.pl word-game list (several licences to choose from), PoliMorf and Morfeusz
  for morphology, and frequency from a corpus whose licence allows derived data.
- **Frequency:** `wordfreq` is CC BY-SA. S3a checks whether shipping derived results in the game is
  allowed.
- **EN and DE:** decided before their pipelines run (T-0461, T-0470).

Every source's licence and attribution go into the in-game licences screen (FR-SET-03) and
`pipeline/sources/README.md`.

### P1 validation implementation (T-0126)

`wg build --lang pl --from validate --to validate` reads the grid predecessor and
canonical pinned tiers artifact. It checks current source pins, rules and override
hashes, handmade input digest and intent, then rebuilds each eligible word pool
from the tier index to verify complete bonuses. Invalid input fails before the
validation artifact is replaced; valid grid collections retain their ordering,
identities and contents, with validation counts and schema hashes added.

`wordgame_pipeline.validate.validate_level` applies the actual shared level schema
and the same word/geometry rules to final level objects. `SchemaRegistry(root)`
meta-validates the three local schemas and uses pinned `jsonschema==4.26.0` for
Draft 2020-12 validation. `validate_schema(name, document)` validates level, pack
or manifest structure; `validate_grid_entry` applies common schema fragments and
semantic checks to pre-export entries. Registered local references retain their
root context; retrieval of unknown resources always fails without network access.
Programmatic callers must supply finite JSON values. Errors expose deterministic
paths and reasons as ValueError. All schemas are loaded once per stage.

Before export, schema property rules apply to the available grid fields. IDs,
sequencing, difficulty, landmark flags and packs are assigned by export, not by
validation. An eight-tile pre-export wheel remains a candidate; its final exported
level must satisfy the schema's landmark gate. P2 slot balance windows, pixel
geometry, similarity dedupe, released-slot lock enforcement and manifest/pack
semantic validation belong to their later tasks. Hand-authored levels have no
validation exemption. The exporter requires explicit slot/version options; see the T-0127 section below.

## P1 deterministic campaign export (T-0127)

The export stage rechecks current pinned tiers, source/override/handmade provenance,
all grid entries and the recorded validation schema hashes. It then validates every
complete level and the shared pack/manifest structures. The stage artifact retains
its predecessor hash, selection options and exact output documents, so output can
be traced to the pinned upstream artifacts without adding manifest fields.

```sh
uv run wg build --lang pl --from export --to export --slots 30 --content-version 1
uv run wg build --lang pl --from export --to export --slots 30 --content-version 1 --check
```

`--slots` (15–9999) and `--content-version` (positive integer) are explicit. The
four-digit campaign pack filename contract sets the current upper slot limit.
`--output` overrides the default `<pipeline-root-parent>/game/content/pl` directory.
`--check` requires export-only selection and compares every output byte without
writing either content or stage artifacts. `--plan` never exports or requires these
options. Ordinary builds ending before export keep their previous interface.

P1 selection preserves authored slots and requires handmade onboarding slots 1–15.
Authored slots may also pin the remainder of an unreleased prototype. T-0152
uses this existing mechanism to curate all 65 Polish prototype slots by word
familiarity after Chris's playtest; automatic ordering is not a lexical rating.
It chooses automatic entries by wheel size then candidate ID, without reusing an
entry or decreasing automatic wheel size. Generated eight-tile candidates remain
unshipped; only handmade eight-tile levels receive `landmark: true`, outside
onboarding. Placements sort by word, establishing stable hint/reveal tie order.
Difficulty is serialized as `0.0`; no P2 scoring or curve is invented.

Crossword word occurrences are separated by at least 100 slots, including looking
ahead to pinned handmade levels. Bonus lists do not enter this spacing rule.
Selection is deterministic and greedy: exhaustion fails at the exact slot rather
than relaxing spacing, changing authored intent or claiming an optimal sequence.
Missing onboarding is a hard error. T-0130/T-0131 supply reviewed authored content;
T-0127 implements the exporter and ships no placeholder campaign.

Packs contain 100 levels except the final partial pack; inclusive filename ranges
and manifest ranges agree, and SHA256 covers canonical UTF-8 pack bytes including
the final newline. An identical rebuild retains the chosen version and all bytes.
A changed export to an existing language directory requires the previous version
plus one. This clarifies the version increase as a new content revision, rather
than increasing it for a byte-identical rebuild.

Publication stages a whole language directory before replacement and restores the
previous directory if replacement fails. Existing files must belong to the valid,
hashed manifest; symlinks and unmanaged files are rejected. If rollback itself
fails, the sibling temporary directory retains the old copy for recovery. Directory
replacement is a single-writer operation, with no concurrent-reader or power-loss
transaction guarantee. A failed publication may leave a newly built ignored export
artifact, but preserves existing content on handled I/O failures. Release locks
(T-0302), the `validate-content` CI entry point (T-0128), and human play QA remain
separate tasks.

## Shipped content validation (T-0128)

`uv run wg validate-content` is the read-only local/CI entry point (also
`make content-validate`). It checks canonical shared schemas, manifest ranges,
exact pack hashes, identities, complete level word/bonus semantics, geometry,
P1 ordering/onboarding and the 100-slot crossword spacing policy. Unsafe or
unmanaged files, stale provenance and missing content/evidence fail.
Before T-0131 first ships content, absence of both campaign and evidence prints
an explicit SKIP. Once either exists, the other is required. Release-lock checks
will be added inside this command in T-0302, without changing CI wiring.

CI does not download dictionaries or use ignored native build artifacts. A content
PR runs `uv run wg validate-content --prepare-evidence` after export, then commits
its generated `pipeline/content-evidence/pl.json` alongside packs. The evidence
contains the authoritative tier of every eligible form for the shipped wheels,
the full native tier artifact SHA256, manifest hash and current language/source/
annotation/override/handmade provenance. Preparation reads current canonical
native tiers and validates content before atomically replacing the evidence.
This compact index belongs to offline tooling; it is not a runtime dictionary.

Trust boundary: CI verifies shipped content against the committed generated tier
extract and current pins. It does not repeat full morphology/frequency annotation
or prove a manually altered extract's membership against downloaded source bytes.
Reproducing evidence from the pinned native pipeline and reviewing content diffs
remain part of a content PR. Ordinary validation never writes evidence or content.
