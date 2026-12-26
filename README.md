# OutRun Unlimited

A source-built extension for the unencrypted Out Run Rev B arcade board.
The local MAME candidate uses the four existing main CPU EPROMs. Sub CPU,
audio, road and graphics chips are unchanged.

## Play

From PowerShell at the project root, launch the verified local package with
`./tools/Start-Mame.ps1`. The installed MAME archive is left alone. MAME
will report four changed program checksums against the original set.

Insert a coin. Steer left for **Classic** or right for **Unlimited**.
The arrows mark your choice. Press Start once to choose the mode, then
steer and press Start again on the original music screen.

| Mode | Stages | Measured top speed | Ranking |
| --- | --- | --- | --- |
| Classic | Five stages with the original branching | 293 km/h | Classic scores |
| Unlimited | All 15 in course-table order, either turn | 333 km/h | Unlimited scores |

Both modes correct shift carry during launch, engine re-engagement and
off-road driving. The normal counter now reads COWREDIT or COWREDITS.
The tables hold 20 scores each for the powered session. Reset restores
the defaults, as on the original. The five-row map shows a route to the
current node in Unlimited. It cannot represent the whole 15-stage tour.
The final stage goes to ending E.

## Rebuild and check

The current workstation is set up. For a fresh Windows checkout, use Python
3.13 and run `./tools/Setup.ps1` for vasm and local dependencies. Set the
MAME and Ghidra paths in project.json. The original local merged archive
belongs at `roms/outrun.7z`. Keep it immutable. The checked-in source already
contains the program reconstruction. Do not rerun bootstrap over it.

```powershell
./build.ps1 -Tree originals
./build.ps1 -SkipDeployment
python tools/test_game.py
./tools/Start-Mame.ps1
```

For source-only checks, run Setup.ps1 with -SourceOnly and build either tree
with -SkipPackaging. The local builds use isolated output directories and
never deploy. The switch -SkipDeployment is accepted for compatibility.
No assembler, Ghidra database or complete game archive is checked in.

- [Reusable arcade workflow](docs/ARCADE_WORKFLOW.md)
- [Hardware and input map](src/originals/HARDWARE_MAP.md)
- [Rev B game traces](src/originals/GAME_RULE_TRACES.md)
- [Changes, tests and outstanding checks](docs/VALIDATION.md)
- [Variation assembly](src/outrun-unlimited/asm/unlimited.asm)

**Hardware status** ? Test candidate only. The chip sizes and internal
service-check values are verified. Complete interactive runs, service tests,
hardware timing and the physical board review remain open.

