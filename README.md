# OutRun Unlimited

A source-built extension for the unencrypted Out Run Rev B arcade board.
The local MAME candidate uses the four existing main CPU EPROMs. Sub CPU,
audio, road and graphics chips are unchanged.

## Play

Double-click `Start-Mame.bat` in the project root or run it from Command Prompt.
In PowerShell, run `.\Start-Mame.ps1`. Both launch the verified local package
and leave the installed MAME archive alone. MAME
will report four changed program checksums against the original set.

Insert a coin. Steer left for **Classic** or right for **Unlimited**.
The static blue screen shows an example five-stage route under Classic
and all 15 stops under Unlimited. The arrows mark your choice. Press Start
once to choose the mode, then steer and press Start again on the original
music screen. The driving sounds stop when the menu opens. Ocean waves
play through mode selection and continue onto the music screen.

| Mode | Stages | Measured top speed | Ranking |
| --- | --- | --- | --- |
| Classic | Five stages with the original branching | 293 km/h | Classic scores |
| Unlimited | All 15, top to bottom within each row | 320 km/h | Unlimited scores |

The **better grip** setting in Unlimited increases steering response by
16.7% over Classic at every speed on pavement. This gives about 9.8%
more steering response than the previous Unlimited setting. The original
speed and curve adjustments still apply. Unbraked speed loss on sustained
grass contact is 10% stronger in Unlimited. Both modes reward the inside
line on both bends of a right fork, just as on a left fork.

Both modes correct shift carry during launch, engine re-engagement and
off-road driving. When all four tires return to pavement, the pedals
respond immediately at the speed you carried out of the grass. You still
have to accelerate to regain the speed you lost.

The normal counter reads COWREDIT or COWREDITS.

The SCORE label and digits sit one tile farther left in both modes.
Two blank cells separate an eight-digit score from RACE. In Unlimited
the icon beside STAGE fills in the same order as the high-score display.
Stage 6 shows five completed stops. All 15 light up at the finish.
Classic retains its branching route.

The upper right shows **LAP** for the current leg and **RACE** for the
whole run. Both start at GO. Each checkpoint freezes the completed split
in a banner while the next lap starts. At the finish, **FINAL LAP** stays
above the bonus tally for at least four seconds. Both clocks remain frozen
through the ending. Finishing records use the same frame conversion as RACE.

The bonus pays 100,000 points per remaining tenth. With 39.1 seconds left,
the bonus is 39,100,000 points. Countdown speed and checkpoint awards are
unchanged.

The tables hold 20 scores each for the powered session. Reset restores
the defaults, as on the original. Attract mode shows Classic scores first,
then Unlimited scores, then the title. The Classic ROUTE column shows the
path taken. The Unlimited STAGES column fills one red mark per completed
stage, working down each column from left to right. Passing the goal fills
all 15 marks. The factory entries stay blank until replaced.

Unlimited visits stage 1, then stage 2 left and stage 2 right, then all
three stage 3 courses from left to right. It follows the same pattern for
stages 4 and 5 regardless of which fork you drive through. The last course
is the all-right finish. After the race, the little red car
retraces your run on one snaking road past 15 landmarks. It moves at twice
the Classic replay pace and stops where you ran out of time. COURSE shows
your progress toward the trophy across all 15 stages. Each stage counts
equally, and only a completed run shows 100%. Classic keeps the
original branching course map.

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
./Start-Mame.ps1
```

The local test command runs six [timing checks](docs/PERFORMANCE.md)
and 35 gameplay cases. To repeat the timing checks alone, run
`python tools/test_performance.py`. Keep both verified build archives
available. Inspect the [reference results](docs/PERFORMANCE.json) for
the measured margins, inputs and sound service gaps.

For a new arcade game, run
`python skills/arcade-project-setup/scripts/setup.py --install` once to
install the portable workflow in Codex. Invoke `$arcade-project-setup`
in the target project. The skill carries the workflow with it. Its
scaffold preserves existing files and stops on conflicting content.

For source-only checks, run Setup.ps1 with -SourceOnly and build either tree
with -SkipPackaging. The local builds use isolated output directories and
never deploy. The switch -SkipDeployment is accepted for compatibility.
No assembler, Ghidra database or complete game archive is checked in.

- [Reusable arcade workflow](docs/ARCADE_WORKFLOW.md)
- [Hardware and input map](src/originals/HARDWARE_MAP.md)
- [Rev B game traces](src/originals/GAME_RULE_TRACES.md)
- [Changes, tests and outstanding checks](docs/VALIDATION.md)
- [Variation assembly](src/outrun-unlimited/asm/unlimited.asm)

**Hardware status** remains experimental. The chip sizes and internal
service-check values are verified. Complete interactive runs, service tests,
hardware timing and the physical board review remain open.
