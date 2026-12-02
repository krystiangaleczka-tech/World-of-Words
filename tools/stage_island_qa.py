#!/usr/bin/env python3
"""Stage the pinned Polish island preview outside the tracked game."""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import tempfile
from pathlib import Path, PurePosixPath


def _digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def _content_files(content: Path, expected_digest: str) -> list[Path]:
    manifest_path = content / "manifest.json"
    if _digest(manifest_path) != expected_digest:
        raise ValueError("The manifest does not match the ranked island artwork catalog")
    manifest = json.loads(manifest_path.read_bytes())
    if manifest["lang"] != "pl" or manifest["slots"] != 10_000:
        raise ValueError("Expected a ranked Polish campaign with 10,000 levels")

    files = [Path("manifest.json")]
    for pack in manifest["packs"]:
        relative = PurePosixPath(pack["file"])
        if (
            relative.parts[:1] != ("packs",)
            or len(relative.parts) != 2
            or relative.suffix != ".json"
        ):
            raise ValueError(f"Invalid campaign pack path: {relative}")
        path = content.joinpath(*relative.parts)
        if path.resolve().parent != content / "packs" or _digest(path) != pack["sha256"]:
            raise ValueError(f"Campaign pack failed verification: {relative}")
        files.append(Path(relative))
    return files


def stage(repo: Path, content: Path, output: Path) -> None:
    game = repo.resolve() / "game"
    content = content.resolve()
    if output.is_symlink():
        raise ValueError("The output must be a new directory outside the source game")
    output = output.resolve()
    if output.exists() or output.is_relative_to(game):
        raise ValueError("The output must be a new directory outside the source game")

    original_art = repo / "docs/qa/T-0492/art"
    island_art = repo / "docs/qa/T-0493/art"
    catalog = json.loads((island_art / "islands.json").read_bytes())
    files = _content_files(content, catalog["manifest_sha256"])
    digests = json.loads((repo / "docs/qa/T-0499/artwork-sha256.json").read_bytes())
    assets = {
        path.name: path for folder in (original_art, island_art) for path in folder.glob("*.webp")
    }
    for theme in catalog["themes"]:
        for name in [theme["marker"], *theme["backgrounds"]]:
            if name not in assets or _digest(assets[name]) != digests.get(name):
                raise ValueError(f"Preview artwork failed verification: {name}")

    def ignore(directory: str, names: list[str]) -> set[str]:
        ignored = {".godot"} & set(names)
        if Path(directory) == game / "content":
            ignored.add("pl")
        return ignored

    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".island-qa-", dir=output.parent) as temp:
        project = Path(temp) / "preview"
        shutil.copytree(game, project / "game", ignore=ignore)
        target_content = project / "game/content/pl"
        for relative in files:
            target = target_content / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(content / relative, target)
        _content_files(target_content, catalog["manifest_sha256"])

        target_art = project / "game/assets/art/qa-campaign"
        target_art.mkdir(parents=True)
        for path in [*assets.values(), original_art / "catalog.json", island_art / "islands.json"]:
            target = target_art / path.name
            shutil.copy2(path, target)
            if path.name in digests and _digest(target) != digests[path.name]:
                raise ValueError(f"Preview artwork changed during staging: {path.name}")

        target_tools = project / "tools"
        target_tools.mkdir()
        for name in ("android_debug_build.py", "export_smoke.gd"):
            shutil.copy2(repo / "tools" / name, target_tools / name)
        # Reserve the destination atomically. A directory rename could replace an empty rival.
        output.mkdir()
        try:
            (project / "game").rename(output / "game")
            (project / "tools").rename(output / "tools")
        except BaseException:
            shutil.rmtree(output)
            raise


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--content", required=True, type=Path, help="Ranked content/pl directory")
    parser.add_argument(
        "--output", required=True, type=Path, help="New disposable project directory"
    )
    args = parser.parse_args()
    try:
        stage(Path(__file__).resolve().parents[1], args.content, args.output)
    except (OSError, ValueError, KeyError) as error:
        parser.exit(1, f"Could not stage island preview: {error}\n")
    print(f"Staged verified Polish island preview at {args.output.resolve()}")


if __name__ == "__main__":
    main()
