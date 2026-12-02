from __future__ import annotations

import hashlib
import json
from pathlib import Path

import pytest

from tools.stage_island_qa import stage


@pytest.fixture
def staging_input(tmp_path: Path) -> tuple[Path, Path, Path]:
    repo = tmp_path / "source"
    content = tmp_path / "ranked"
    output = tmp_path / "staged"
    stock = repo / "game/content/pl"
    stock.mkdir(parents=True)
    (stock / "stock.json").write_text("{}")
    (repo / "game/.godot").mkdir()

    pack = content / "packs/levels.json"
    pack.parent.mkdir(parents=True)
    pack.write_text("[1]")
    manifest = content / "manifest.json"
    manifest.write_text(
        json.dumps(
            {
                "lang": "pl",
                "slots": 10_000,
                "packs": [
                    {
                        "file": "packs/levels.json",
                        "sha256": hashlib.sha256(pack.read_bytes()).hexdigest(),
                    }
                ],
            }
        )
    )

    original = repo / "docs/qa/T-0492/art"
    island = repo / "docs/qa/T-0493/art"
    original.mkdir(parents=True)
    island.mkdir(parents=True)
    (original / "catalog.json").write_text("{}")
    (original / "river.webp").write_bytes(b"view")
    (island / "marker.webp").write_bytes(b"marker")
    verification = repo / "docs/qa/T-0499"
    verification.mkdir()
    (verification / "artwork-sha256.json").write_text(
        json.dumps(
            {
                name: hashlib.sha256(data).hexdigest()
                for name, data in (("river.webp", b"view"), ("marker.webp", b"marker"))
            }
        )
    )
    (island / "islands.json").write_text(
        json.dumps(
            {
                "manifest_sha256": hashlib.sha256(manifest.read_bytes()).hexdigest(),
                "themes": [{"marker": "marker.webp", "backgrounds": ["river.webp"]}],
            }
        )
    )
    (repo / "tools").mkdir()
    for name in ("android_debug_build.py", "export_smoke.gd"):
        (repo / "tools" / name).touch()
    return repo, content, output


def test_stages_content_and_art_without_touching_stock(
    staging_input: tuple[Path, Path, Path],
) -> None:
    repo, content, output = staging_input
    stage(repo, content, output)
    assert (output / "game/content/pl/packs/levels.json").read_text() == "[1]"
    assert (output / "game/assets/art/qa-campaign/marker.webp").read_bytes() == b"marker"
    assert (repo / "game/content/pl/stock.json").exists()
    assert not (output / "game/content/pl/stock.json").exists()
    assert not (output / "game/.godot").exists()


def test_rejects_modified_pack_before_creating_output(
    staging_input: tuple[Path, Path, Path],
) -> None:
    repo, content, output = staging_input
    (content / "packs/levels.json").write_text("[2]")
    with pytest.raises(ValueError, match="pack failed verification"):
        stage(repo, content, output)
    assert not output.exists()


def test_preserves_an_existing_output(staging_input: tuple[Path, Path, Path]) -> None:
    repo, content, output = staging_input
    output.mkdir()
    (output / "user-file").write_text("keep")
    with pytest.raises(ValueError, match="new directory"):
        stage(repo, content, output)
    assert (output / "user-file").read_text() == "keep"


def test_rejects_corrupted_art_before_creating_output(
    staging_input: tuple[Path, Path, Path],
) -> None:
    repo, content, output = staging_input
    (repo / "docs/qa/T-0493/art/marker.webp").write_bytes(b"")
    with pytest.raises(ValueError, match="artwork failed verification"):
        stage(repo, content, output)
    assert not output.exists()


def test_reserves_output_without_replacing_a_concurrent_directory(
    staging_input: tuple[Path, Path, Path], monkeypatch: pytest.MonkeyPatch
) -> None:
    repo, content, output = staging_input
    mkdir = Path.mkdir
    rival_inode = None

    def create_rival(
        path: Path, mode: int = 0o777, parents: bool = False, exist_ok: bool = False
    ) -> None:
        nonlocal rival_inode
        if path == output:
            mkdir(output)
            rival_inode = output.stat().st_ino
        mkdir(path, mode=mode, parents=parents, exist_ok=exist_ok)

    monkeypatch.setattr(Path, "mkdir", create_rival)
    with pytest.raises(FileExistsError):
        stage(repo, content, output)
    assert output.stat().st_ino == rival_inode
    assert not any(output.iterdir())
