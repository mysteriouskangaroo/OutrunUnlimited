# OutRun Unlimited

A source-built extension for the unencrypted Out Run Rev B arcade board.
The local MAME candidate changes the four main CPU EPROMs and the 32 KiB
sound program EPROM (`epr-10187.88`). All five fit their existing sockets.
The sub CPU, music data, PCM samples, road and graphics are unchanged.

## Play

Double-click `Start-Mame.bat` in the project root or run it from Command Prompt.
In PowerShell, run `.\Start-Mame.ps1`. Both launch the verified local package
and leave the installed MAME archive alone. MAME
will report five changed program checksums against the original set.

Insert a coin. Steer left for **Classic** or right for **Unlimited**.
The static blue screen shows an example five-stage route under Classic
and all 15 stops under Unlimited. The arrows mark your choice. Press Start
once to choose the mode, then steer and press Start again on the original
music screen. The driving sounds stop when the menu opens. Ocean waves
play through mode selection and continue onto the music screen.

| Mode | Stages | Measured top speed | Ranking |
| --- | --- | --- | --- |
| Classic | Five stages with the original branching | 293 km/h | Classic scores |
| Unlimited | All 15, top to bottom within each row | 333 km/h | Unlimited scores |

The **better grip** setting in Unlimited increases steering response by
16.7% over Classic at every speed on pavement. This gives about 9.8%
more steering response than the previous Unlimited setting. The original
steering adjustments for speed and curvature still apply. Without
braking, Unlimited loses speed on grass 26.5% faster than Classic.

Classic and Unlimited both reward an inside line with **25% more of the
original cornering bonus**. A line that earned 4.6% more distance per
update now earns about 5.8%. Center and outside travel stay the same.
Both fork arms measure the line from the center of the chosen road
and use the same calculation as ordinary corners. Tighter corners give a
larger advantage. The gain stops increasing at the last position with
both tires on pavement. Cutting across the grass still costs speed.

Unlimited adds traffic more often as you pick up speed and clear gates.
Slowing down gives you room to recover. Cars taking the other road at a
fork leave the race instead of reappearing together at the merge. Later in
the race, cars can change lanes more often while still in the distance.
They can finish a move already in progress close to you. Classic retains
the original traffic rules.

Unlimited finishes the descent at the end of a hill even when the
previous hill ran long. The road returns to level before the next stage.

In either mode the selected song restarts from the beginning on long
races. The sound driver keeps tracking engine speed across the restart.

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
and 36 gameplay cases. To repeat the timing checks alone, run
`python tools/test_performance.py`. Keep both verified build archives
available. Inspect the [reference results](docs/PERFORMANCE.json) for
the measured margins, inputs and sound service gaps. Run
`python tools/test_game.py --extended` after radio or fork changes to
compare five complete fork runs and play through all three songs in
real game time with host sound output disabled. Run
`python tools/test_game.py --grade` to check all 14 Unlimited stage
transitions, including the height change near the end of stage 2.
`python tools/test_game.py --curves` compares 4,020 road increments
across both modes, including all 154 curved sections, both fork bends
and 880 checks around the pavement edge. Run
`python tools/test_game.py --traffic` for the lane and spawn rules in
both modes, plus three Unlimited runs through all 14 forks. The installer
requires a passing traffic report for the current archive.

To install after testing, run
`python tools/install_mame.py "C:\games\mame\MAME 0.158 ROMs"`.
This checks the ZIP in MAME, saves the previous ZIP in `build/`, replaces
`outrun.zip` and verifies the installed copy.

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
