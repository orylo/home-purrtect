# Pearl redesign implementation plan

Goal: replace every live Pearl sprite with approved D v3 design, add seated motion.
Architecture: generated transparent 3×2 sheets; mechanical slicing and common-scale 512px canvases; existing paths stay compatible. Dedicated installer runs after legacy rebuilds. No balance or unrelated unlock-flow changes.
Spec: docs/art/pearl-concepts-2026-10-23/D-model-v3-prompt.md and user approval to apply all sprites.

- [x] Generate six mood poses plus six frames each idle/talk/gesture/seated (30 drawings), verify eyes, bow, bare hands, pumps and neutral standing feet.
- [x] Install at assets/act1/pearl/{0..5}.png and animation/{0..23}.png; retain animation names and add seated. Shared scale/footline; no synthetic interpolation.
- [x] Preserve reinstall chain, correct portrait crop if necessary, connect seated mood for Pearl shy conversation while preserving tests for other NPCs.
- [x] Verify alpha/bounds/distinct frames, animation resource loading, NPC mood routing and actual Pearl/home/cutscene screenshots; run relevant regressions, bump BUILD and STATUS.

Review focus: eye alignment during talk; ribbon not mistaken for tail; white blouse against fur; standing grounded feet; face not clipped in portraits. Pixel tests cannot establish artistic eye correctness; manually inspect contact sheets.
