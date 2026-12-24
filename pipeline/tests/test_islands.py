"""The shipped island campaign and daily pool rebuild from committed inputs only."""

import json
import shutil
from pathlib import Path

import pytest
from wordgame_pipeline.config import canonical_bytes, load_config
from wordgame_pipeline.content import validate_content
from wordgame_pipeline.islands import build, load_input

PIPELINE = Path(__file__).parents[1]
CONTENT = PIPELINE.parent / "game/content"


def workspace(tmp_path: Path) -> tuple[Path, Path]:
    root = tmp_path / "pipeline"
    shutil.copytree(PIPELINE, root, ignore=shutil.ignore_patterns("tests", "src", "__pycache__"))
    content = tmp_path / "content"
    shutil.copytree(CONTENT, content)
    return root, content


def test_export_is_reproducible(tmp_path: Path) -> None:
    root, content = workspace(tmp_path)
    config = load_config(root, "pl")
    version = json.loads((content / "pl/manifest.json").read_text())["content_version"]
    build(root, config, content, version)
    for path in sorted((CONTENT / "pl").rglob("*.json")):
        relative = path.relative_to(CONTENT)
        assert (content / relative).read_bytes() == path.read_bytes(), relative
    assert (root / "content-evidence/pl.json").read_bytes() == (
        PIPELINE / "content-evidence/pl.json"
    ).read_bytes()


def test_shipped_catalogue_shape() -> None:
    config = load_config(PIPELINE, "pl")
    assert validate_content(PIPELINE, config, CONTENT) == 400
    manifest = json.loads((CONTENT / "pl/manifest.json").read_text())
    assert [len(manifest[key]) for key in ("regions", "locations")] == [4, 16]
    assert manifest["daily"]["count"] == 366
    data, _digest = load_input(PIPELINE, "pl")
    wheels = ["".join(sorted(entry["letters"])) for entry in data["campaign"] + data["daily"]]
    assert len(set(wheels)) == len(wheels)
    assert {len(wheel) for wheel in wheels} <= {4, 5, 6, 7}


@pytest.mark.parametrize("field", ["words", "layout", "daily"])
def test_edited_input_or_pack_is_rejected(tmp_path: Path, field: str) -> None:
    root, content = workspace(tmp_path)
    source = root / "content-inputs/pl-islands.json"
    if field == "daily":
        pack = content / "pl/packs/d-0001-0366.json"
        data = json.loads(pack.read_text())
        data["levels"][0]["difficulty"] = 1.0
        pack.write_bytes(canonical_bytes(data))
    else:
        data = json.loads(source.read_text())
        if field == "words":
            data["words"]["bonus_ok"].append("XYZ")
        else:
            data["campaign"][0]["words"][0][1] += 1
        source.write_text(json.dumps(data, ensure_ascii=False))
    with pytest.raises(ValueError):
        validate_content(root, load_config(root, "pl"), content)
