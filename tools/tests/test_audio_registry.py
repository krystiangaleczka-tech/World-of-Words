"""Audio metadata, real assets and named-call validation enforced by existing CI."""

import json
import shutil
import struct
import wave
from pathlib import Path

import pytest

from tools.check_registries import load_audio, scan_calls

ROOT = Path(__file__).resolve().parents[2]


CUES = {
    "tile_touch",
    "word_valid",
    "word_bonus",
    "word_already",
    "word_invalid",
    "level_complete",
    "shuffle",
    "hint",
}


def test_shipped_audio_is_source_attributed_and_clean():
    cues, errors = load_audio(ROOT)
    assert errors == []
    assert set(cues) == CUES
    notice = (ROOT / "game/assets/audio/p1/NOTICE.md").read_text()
    assert "CC0-1.0" in notice and "tools/generate_audio.py" in notice
    assert (ROOT / "tools/generate_audio.py").is_file()
    for cue in CUES:
        with wave.open(str(ROOT / f"game/assets/audio/p1/{cue}.wav")) as stream:
            assert stream.getframerate() == 44100
            assert 0.1 < stream.getnframes() / stream.getframerate() < 3.0
            frames = stream.readframes(stream.getnframes())
        samples = struct.unpack(f"<{len(frames) // 2}h", frames)
        assert 4000 < max(map(abs, samples)) < 32000, f"{cue} is silent or clipped"
        assert abs(samples[-1]) < 200, f"{cue} ends with a click"


def test_music_loop_is_small_and_credited():
    music = ROOT / "game/assets/audio/music/sky_islands.ogg"
    assert music.read_bytes()[:4] == b"OggS"
    assert music.stat().st_size < 1_000_000
    assert "sky_islands.ogg" in (ROOT / "game/assets/audio/p1/NOTICE.md").read_text()
    assert "loop=true" in music.with_suffix(".ogg.import").read_text()


@pytest.fixture
def root(tmp_path):
    for folder in ("game/services/audio", "game/data/audio", "game/assets/audio/p1"):
        shutil.copytree(ROOT / folder, tmp_path / folder)
    return tmp_path


@pytest.mark.parametrize("problem", ["unknown_field", "missing_asset", "bad_wav", "missing_schema"])
def test_broken_audio_fails_closed(root, problem):
    path = root / "game/data/audio/cues.json"
    data = json.loads(path.read_bytes())
    if problem == "unknown_field":
        data["cues"]["tile_touch"]["unknown"] = True
        path.write_text(json.dumps(data))
    elif problem == "missing_asset":
        (root / "game/assets/audio/p1/tile_touch.wav").unlink()
    elif problem == "bad_wav":
        (root / "game/assets/audio/p1/tile_touch.wav").write_bytes(b"broken")
    else:
        (root / "game/services/audio/registry.schema.json").unlink()
    assert load_audio(root)[1]


def test_literal_audio_calls_are_registered_and_dynamic_calls_are_counted(root):
    source = root / "game/features/probe.gd"
    source.parent.mkdir(parents=True)
    source.write_text('extends Node\nfunc run():\n\tAudio.play(&"typo")\n\tAudio.play(variable)\n')
    cues, _ = load_audio(root)
    errors, dynamic = scan_calls(root, {}, {}, cues)
    assert len(errors) == 1 and "unregistered Audio.play" in errors[0]
    assert dynamic == 1
    source.write_text('extends Node\nfunc run():\n\tAudio.play(&"tile_touch")\n')
    assert scan_calls(root, {}, {}, cues) == ([], 0)
