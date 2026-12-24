"""Frozen 65-level P1 campaign for the editorial tools that were written against it.

The shipped campaign moved to the island catalogue (T-0500). The P1 rebuild, review packet and
familiarity tools still describe the older authored campaign, so their tests run on this copy.
"""

import atexit
import shutil
import tempfile
from pathlib import Path

LIVE = Path(__file__).resolve().parents[1]
SNAPSHOT = LIVE / "tests/fixtures/p1"


def _build() -> Path:
    repo = Path(tempfile.mkdtemp(prefix="wow-p1-"))
    atexit.register(shutil.rmtree, repo, ignore_errors=True)
    shutil.copytree(LIVE, repo / "pipeline", ignore=shutil.ignore_patterns("tests", "__pycache__"))
    shutil.copy(LIVE.parent / "NOTICE", repo)
    shutil.copytree(SNAPSHOT, repo, dirs_exist_ok=True)
    shutil.copy(LIVE.parent / "game/content/NOTICE", repo / "game/content")
    return repo


REPO = _build()
PIPELINE = REPO / "pipeline"
CONTENT = REPO / "game/content"
