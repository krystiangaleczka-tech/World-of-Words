# Inter — T-0208

Unmodified source: Google Fonts commit bd8f81ddb5c74d5c8897b36ad88b440266245103.
Inter.ttf: https://raw.githubusercontent.com/google/fonts/bd8f81ddb5c74d5c8897b36ad88b440266245103/ofl/inter/Inter%5Bopsz,wght%5D.ttf
SHA256:29160a80ff49ddcab2c97711247e08b1fab27a484a329ce8b813d820dc559031.
OFL.txt is the full pinned SIL OFL licence (SHA256
5b9321a4298cfeb6b34354164a1c3afc3db114569984c502b9b35d988fd58c57).
Keep the notices with the font; future Settings Licences must expose them.
Owner selection is recorded in T-0205 decision0011 at5eaa29c; that draft source remains pinned.

The theme generator creates Inter.res (a compressed FontFile with exactly the unchanged
TTF bytes) and inter_regular/semibold/bold/extrabold/numeric.tres. The standalone base
lets the project theme load before the first TTF import on a fresh checkout. Do not edit
Inter.res; source hash/native glyph tests verify it.
Weights400/600/700/800, optical size14, cv08/cv05 alternate I/l glyphs; numeric700
also sets tnum1 and pnum0. No synthetic emboldening. Do not edit these .tres by hand.
Run the command in game/ui/theme/README.md from the repo root. The generator also
writes font_license.tres containing the full OFL notice for the existing all_resources
export, which does not include arbitrary raw .txt. Future Settings Licences reads that
resource; no export settings change is needed.
Native font coverage/shaping is automated; actual phone/iPhone readability remains QA.

# Fraunces — T-0500

Unmodified `ofl/fraunces/Fraunces[SOFT,WONK,opsz,wght].ttf` from the Google Fonts repository
(https://github.com/google/fonts). Licence: SIL OFL 1.1 in OFL-Fraunces.txt.
Used for headings and puzzle letters (weights 700/800, optical size 40, SOFT 100, WONK 0).
The theme generator writes Fraunces.res and fraunces_bold/extrabold.tres; do not edit them by hand.
