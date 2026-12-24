"""Export the reviewed island campaign and daily pool from committed layouts [T-0500].

Slots 1-15 stay the authored onboarding levels. Later slots and the daily pool come from
``content-inputs/<lang>-islands.json``: explicit layouts plus a word list with tiers. The export is
a pure function of committed files, so repeated runs are byte-identical.
"""

import argparse
import hashlib
from pathlib import Path

from . import __version__
from .candidates.core import WordIndex
from .candidates.handmade import load_handmade
from .config import LanguageConfig, canonical_bytes, load_config, parse_json
from .content import digest, provenance, validate_content
from .content_limits import pack_filename
from .grid.geometry import validate_geometry
from .stages import _write_atomic

ONBOARDING_SLOTS = 15
PACK_SPAN = 100
SUPPLEMENT_FIELDS = {"input_sha256", "first_slot", "status", "word_source"}


def input_path(root: Path, lang: str) -> Path:
    return root / "content-inputs" / f"{lang}-islands.json"


def load_input(root: Path, lang: str) -> tuple[dict, str]:
    raw = input_path(root, lang).read_bytes()
    data = parse_json(raw.decode("utf-8"))
    if not isinstance(data, dict) or data.get("lang") != lang or data.get("schema_version") != 1:
        raise ValueError("Invalid island campaign input")
    if data["first_slot"] != ONBOARDING_SLOTS + 1:
        raise ValueError("Island campaign must start after onboarding")
    if len(data["islands"]) % len(data["regions"]) != 0:
        raise ValueError("Islands must fill whole regions")
    slots = ONBOARDING_SLOTS + len(data["campaign"])
    if slots != len(data["islands"]) * data["levels_per_island"]:
        raise ValueError("Levels must fill every island")
    return data, digest(raw)


def supplement(data: dict, input_sha256: str) -> dict:
    return {
        "input_sha256": input_sha256,
        "first_slot": data["first_slot"],
        "status": data["word_source"]["status"],
        "word_source": data["word_source"],
    }


def records(data: dict) -> list[dict]:
    tiers = {word: tier for tier in ("level_ok", "bonus_ok") for word in data["words"][tier]}
    return [{"word": word, "tier": tiers[word]} for word in sorted(tiers)]


def _seed(identity: str) -> int:
    return int.from_bytes(hashlib.sha256(identity.encode()).digest()[:6], "big")


def _level(entry: dict, identity: str, index: WordIndex, slot: int | None) -> dict:
    letters = list(entry["letters"])
    layout = tuple((w, x, y, d) for w, x, y, d in entry["words"])
    words = [w for w, *_rest in layout]
    pools = index.pools(letters)
    level = {
        "id": identity,
        "letters": letters,
        "words": [{"w": w, "x": x, "y": y, "dir": d} for w, x, y, d in layout],
        "bonus": sorted((set(pools["level_ok"]) | set(pools["bonus_ok"])) - set(words)),
        "grid": validate_geometry(layout, tuple(words)),
        "difficulty": 0.0,
        "landmark": False,
        "source": "generated",
        "seed": _seed(identity),
        "pipeline": __version__,
    }
    if slot is not None:
        level["slot"] = slot
    return level


def _onboarding(content: Path, index: WordIndex) -> list[dict]:
    """Authored slots keep their shipped letters and layouts; only bonus lists are recomputed."""
    manifest = parse_json((content / "manifest.json").read_text("utf-8"))
    pack = parse_json((content / manifest["packs"][0]["file"]).read_text("utf-8"))
    levels = pack["levels"][:ONBOARDING_SLOTS]
    for level in levels:
        pools = index.pools(level["letters"])
        words = {p["w"] for p in level["words"]}
        level["bonus"] = sorted((set(pools["level_ok"]) | set(pools["bonus_ok"])) - words)
    return levels


def _spans(ids: list[str], each: int, kind: str) -> list[dict]:
    return [
        {
            "id": identity,
            "name_key": f"journey.{kind}.{identity.replace('-', '_')}",
            "first": number * each + 1,
            "last": (number + 1) * each,
        }
        for number, identity in enumerate(ids)
    ]


def build(root: Path, config: LanguageConfig, content_root: Path, content_version: int) -> None:
    lang = config.lang
    data, input_sha256 = load_input(root, lang)
    content = content_root / lang
    index = WordIndex(records(data), config)
    levels = _onboarding(content, index)
    for offset, entry in enumerate(data["campaign"]):
        slot = data["first_slot"] + offset
        levels.append(_level(entry, f"{lang}-c-{slot:06d}", index, slot))
    header = {"schema_version": 1, "lang": lang}
    packs = {}
    entries = []
    for start in range(0, len(levels), PACK_SPAN):
        chunk = levels[start : start + PACK_SPAN]
        first, last = start + 1, start + len(chunk)
        name = pack_filename(first, last)
        packs[name] = canonical_bytes({**header, "kind": "campaign", "levels": chunk})
        entries.append(
            {
                "file": name,
                "kind": "campaign",
                "first": first,
                "last": last,
                "sha256": digest(packs[name]),
            }
        )
    daily = [
        _level(entry, f"{lang}-d-{number:06d}", index, None)
        for number, entry in enumerate(data["daily"], 1)
    ]
    daily_name = f"packs/d-0001-{len(daily):04d}.json"
    packs[daily_name] = canonical_bytes({**header, "kind": "daily", "levels": daily})
    each = data["levels_per_island"]
    per_region = len(data["islands"]) // len(data["regions"])
    locations = _spans(data["islands"], each, "location")
    for number, location in enumerate(locations):
        location["region"] = data["regions"][number // per_region]
        location["postcard"] = f"postcards/{location['id']}.webp"
        location["pieces"] = data["pieces"]
    manifest = {
        **header,
        "content_version": content_version,
        "pipeline": __version__,
        "slots": len(levels),
        "packs": entries,
        "daily": {
            "file": daily_name,
            "count": len(daily),
            "sha256": digest(packs[daily_name]),
        },
        "regions": _spans(data["regions"], each * per_region, "region"),
        "locations": locations,
        "landmarks": [],
    }
    for old in (content / "packs").glob("*.json"):
        if f"packs/{old.name}" not in packs:
            old.unlink()
    for name, raw in packs.items():
        _write_atomic(content / name, raw)
    manifest_raw = canonical_bytes(manifest)
    _write_atomic(content / "manifest.json", manifest_raw)
    evidence_path = root / "content-evidence" / f"{lang}.json"
    previous = parse_json(evidence_path.read_text("utf-8"))
    _authored, handmade_hash = load_handmade(root, index)
    evidence = {
        "schema_version": 1,
        "lang": lang,
        "pipeline": __version__,
        **provenance(root, config),
        "handmade_sha256": handmade_hash,
        "manifest_sha256": digest(manifest_raw),
        "tiers_sha256": previous["tiers_sha256"],
        "records": records(data),
        "supplement": supplement(data, input_sha256),
    }
    _write_atomic(evidence_path, canonical_bytes(evidence))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lang", default="pl")
    parser.add_argument("--content-version", type=int, required=True)
    parser.add_argument("--root", type=Path, default=Path(__file__).parents[2])
    options = parser.parse_args()
    config = load_config(options.root, options.lang)
    content_root = options.root.parent / "game/content"
    build(options.root, config, content_root, options.content_version)
    print(validate_content(options.root, config, content_root), "campaign slots")


if __name__ == "__main__":
    main()
