# Ranked island preview verification

The regenerated 10,000-level campaign matched the catalog hash `b834ba25fee1b1277d3ed5eb63692d690fb2f67292bc1c5fd98354c08d8c0269`. The stage command and Android build recipe are in [T-0493](../T-0493/README.md#build-and-verify).

The verification exercised the full map, saved progress after a touch solve, the shortcut from another map page, and the saved route after restart. A seeded Level 25 save was completed to verify the announcement for Kwitnący Sad. A seeded Level 101 save verified a 50-level island and its independent local position.

| State | Compact | Regular | Tablet |
| --- | --- | --- | --- |
| Active island progress | [Capture](screenshots/map_progress_COMPACT_PL.png) | [Capture](screenshots/map_progress_REGULAR_PL.png) | [Capture](screenshots/map_progress_TABLET_PL.png) |
| My island shortcut | [Capture](screenshots/map_shortcut_COMPACT_PL.png) | [Capture](screenshots/map_shortcut_REGULAR_PL.png) | [Capture](screenshots/map_shortcut_TABLET_PL.png) |
| Island name and local position | [Capture](screenshots/level_island_COMPACT_PL.png) | [Capture](screenshots/level_island_REGULAR_PL.png) | [Capture](screenshots/level_island_TABLET_PL.png) |
| Next island announcement | [Capture](screenshots/level_unlock_COMPACT_PL.png) | [Capture](screenshots/level_unlock_REGULAR_PL.png) | [Capture](screenshots/level_unlock_TABLET_PL.png) |

These are native Godot renders. Physical-device checks remain part of the release gate.
