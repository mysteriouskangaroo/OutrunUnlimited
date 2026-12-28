# OutRun Unlimited

Use [the reusable arcade workflow](docs/ARCADE_WORKFLOW.md) for a new title.
This repository targets the unencrypted Out Run Rev B parent in MAME 0.256.

- Work from the two canonical CPU sources. Keep behavioral edits in
  `src/outrun-unlimited/asm/`. Read the canonical hardware map and game
  traces before changing shared state or assigning memory.
- Never download ROMs. Keep the supplied input, tool installs, complete
  packages, generated chips and Ghidra databases local. Only bootstrap can
  turn supplied CPU data into source. Package using source-built lanes.
- Keep both 68000s, the original eight 64 KiB sockets, RAM, clocks, I/O and
  service tests. Update the two-pass check table. Do not skip comparisons.
  Check the allowed spans, chip layout, return addresses, tile page selection
  and every consumer of an index, especially when repeating a map row.
- After ROM-producing edits run `./build.ps1 -Tree originals` if canonical
  content changed, then `./build.ps1 -SkipDeployment` and `python tools/test_game.py`.
  Keep both local packages current. The local test command runs the
  [timing and input checks](docs/PERFORMANCE.md) before gameplay tests.
  For radio or fork changes also run `python tools/test_game.py --extended`
  to check full song restarts and timed bends on both arms.
  For bend calculations also run `python tools/test_game.py --curves`.
  For traffic changes run `python tools/test_game.py --traffic`. Keep the
  same seeded speed windows when comparing passes, and check merge bursts
  and new lane targets near the player separately from mean car counts.
  For road height changes run `python tools/test_game.py --grade`.
  Investigate new overruns, input delays and sound gaps. Preserve the
  reviewed baseline separately from fresh reports.
  Use `-SkipPackaging` in CI. Keep the experimental package isolated.
- Update anchors, both Ghidra views and verification records when code moves.
  Regenerating a Ghidra view overwrites its imported program. Preserve manual
  work in annotation scripts first.
- When the user requests a MAME install, always overwrite
  `C:\games\mame\MAME 0.158 ROMs\outrun.zip` with a verified ZIP of the
  tested build. Preserve a recoverable backup outside the ROM directory,
  check the ZIP in MAME and verify the installed copy. Keep the local
  build and immutable input 7z files out of the MAME ROM directory.
- Separate emulator coverage from gameplay and hardware clearance. Review
  timing, stack, board revision, EPROM configuration and cabinet outputs
  before any burn. Do not deploy or export physical releases automatically.
