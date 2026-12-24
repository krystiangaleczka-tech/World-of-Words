# T-0500 — how the island levels were generated

As-run record, not a maintained tool: the scripts are kept as `.py.txt` with their original paths.
The product of this run is `pipeline/content-inputs/pl-islands.json`; from there
`wordgame_pipeline.islands` rebuilds every pack byte for byte and CI verifies it.

1. `lex.py` — analyses each KWJP100 form (ARF ≥ 5) with Morfeusz 2 1.99.15 / SGJP.
2. `valid.py`, `sgjp.py` — keep common nouns and inflected forms without qualifiers or proper names;
   compare the result with the 65 P1 wheels whose SJP.PL answer is known.
3. `lvl.py` — split words into `level_ok` (familiar) and `bonus_ok` by ARF.
4. `gen.py`, `run.py` — choose wheels of 4–7 letters along a saw-tooth curve per island, lay out
   connected crosswords, keep the 100-slot answer spacing, and build a separate daily pool.
5. `prep.py`, `mkinput.py` — editorial repairs and the final canonical input.

`ban.txt` lists forms rejected by hand (rude, sad, archaic, abbreviations, foreign names); `ok.txt`
lists forms accepted although the automatic filter dropped them.

Comparison with the P1 wheels: SJP.PL gives 1,384 words, this method finds 1,213, and 1,170 are
shared. The 43 extra words need the SJP.PL cross-check described in decision 0012.
