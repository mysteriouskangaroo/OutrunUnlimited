# OutRun Unlimited verification

The [original report](INITIAL_VALIDATION.json), [variation report](VARIATION_BUILD.json)
and [scenario observations](GAME_TESTS.json) identify the tested source and
packages. Local builds write fresh reports under the tree's build directory.
The tracked records describe the tested revision. Archive timestamps may
change on repackaging. Rerun the scenarios on the new archive.

## Physical layout and tooling

Both trees assembled with vasm 1.9 in 68000 mode. Main and sub each occupy
00000-3FFFF. The builder checks the populated vectors, reserved vector
fill and stack/reset pairs. Variation assembly has fixed hook locations,
word padding and an end-of-image bound. The verifier checks all unchanged
bytes against canonical source, guards allowed offsets and checks jump
targets, padding and the three credit pointers. The original main tail
3D800-3FFFF contains FF fill. Helpers and text use 3D800-3E55F inclusive,
3,424 bytes. All four main devices change. None of the sub devices change.

The final service table in main is 95B1 DCF1 401F 9F44 620A 75C3 6AEB 10FB.
The last four words are unchanged. The two-pass build and independent
source-only run produced the same program bytes. Local packaging preserved
all merged-set members, directories and non-program contents. MAME's stock
file identity warnings are expected for the four changed program chips.
The board's own code still computes and compares its service values.

Both Ghidra projects were imported from source-built images and annotated
through tools/SeedOutRun.java and tools/AnnotateOutRun.java. The original
has 27 main anchors, the variation 60, with one sub path anchor each plus
reset and interrupt entries. Ghidra's MC68020 language is a disassembly
superset. Confirm instructions using the 68000 assembler and tools/trace.py.
For example, run `python tools/trace.py 6288-63de` or
`python tools/trace.py -s 11d0-1210`. Regenerate the analysis views using
tools/Initialize-Ghidra.ps1 with -Tree originals or -Tree outrun-unlimited.

## Variation state and constraints

8634 clears 60000-607FF at cold initialization. The regular 853A reset begins
at 60800. The original score array ends at 60585. The extension uses 60600,
60602, 60604 and 60606 for the resident mode, open flag, selection and
zero-based stage ordinal. The inactive 280-byte table occupies 60620-60737.
Initialization duplicates the native default rows. Changing modes exchanges
70 longwords with 6046E. Same-mode replay leaves the resident table in place.
Rank, initials and record insertion therefore operate on the original buffer.
The two tables are volatile. Their ownership is supported by the reset ranges,
reference review and switch tests. Computed writes in untested service and
long-play paths still warrant observation.

Attract state 2 selects Classic. At the first state 3 timeout, B2CA swaps
in Unlimited, reloads the original timer and resets the ranking display at
CE74. The second timeout advances to the title. A coin takes the existing
exit before the timeout check. Start confirms the chosen table even when
a different one was on screen when the coin arrived.

In state 6 the menu saves 120160-1201DF and 1204C2 in 60740-607C1.
E188 fills tile page F with blue. Existing diagonal tiles draw the links
and text cells mark the stops. At 7948 the normal sprite list terminator
moves to slot zero until confirmation. The standard sprite copy and buffer
swap still run. Steering updates only four text cells. The menu restores
the palette before the original radio setup rebuilds the page.

State 5 draws UNLIMITED at 1107DA within the title oval. Its seven
gradient colors are restored at B31E. The title, selection and course
screens use the same palette backup space at different times.

The Unlimited tour starts each row at the all-left course. In Rev B the
left half increments the slot at 886E. The decimal slots by row are
`0 | 9 8 | 18 17 16 | 27 26 25 24 | 36 35 34 33 32`.
The physical fork side remains live for the road halves.
Palette and tile previews use the upcoming slot minus eight. On entry, the
main CPU publishes the real slot and a bounded row. Repeating a row invalidates
the sub CPU's saved row so it reloads the path. Foreground, background and
tile clearing alternate by ordinal. Native history still contains a valid
four-fork prefix for existing consumers.

## Ranking exit and steering

After initials, the original B700 transition could blank partway through
a frame. B20E could reveal the new grid while traffic and road data were
still being initialized. The exit waits for 7DDA, clears display bit 5 of
60B6F and writes the shadow to 140005, the port also written by 7CA0.
The countdown at 60608 keeps the display off through eight attract ticks.
Credits are still polled. Menu entry gives the road generator five ticks
to leave the screen before revealing the blue page. The interrupt routines
are unchanged. Verify the two extra port writes and raster timing on a board.

C280 receives the signed steering displacement after the original speed
and curve adjustments. Live Unlimited with both wheels on pavement adds
one sixteenth of that displacement. Signed remainders carry in 6060A.
The carry clears on a zero command, off-road contact, mode confirmation
or stock steering. Road curvature, road width and collision movement
remain separate. The steering test reads D0 on entry and at the actual
position write, with wheel input and seeded speed, position and contact.

## Unlimited course replay

344E runs after the 60 original map objects have been initialized. Classic
continues at 345E. For Unlimited the controller at 61880 keeps the car,
ocean and selected scenery. A window into the ending presentation frame
at 116DA supplies the cup at the goal. The former A-E sprite palette is
reused after the pending transfer at 858E. The map restores five tile
palettes and one text color on exit, then calls the native cleanup at 35D8.

The route has 15 legs on page F. Vertical legs span 80 pixels, horizontal
legs 40. Each leg takes 14 logic ticks versus 28 for Classic. The original
map workspace at 60C10, 60C12, 60C14 and 60C2E holds the target, position,
tick count and pause timer. Completed stages add 100 units each. The last
fraction uses the original 355A distance calculation, adding 079C to
260006 during the split before scaling by 094D. The car uses this fraction
to stop at the right place on its current leg. The caption uses the total
across all 15 equal stages, rounded down to a whole percent. Only a finish
sets the target to 1500, shown as 100%. D584 still clears the finish flag.

For example, the stage 6 test stops 100 units into the fork. The map
estimates 86 hundredths of that leg. Five complete legs plus the fraction
give `floor(586 / 15) = 39` percent of the course. A separate test checks
the caption at every step up to the trophy.

Row counters keep aggregate time. Repeated rows reset their HUD lap and
preserve the last lap for checkpoint display. Long-run records have a second
minutes digit. A BCD time award crossing 99 saturates at 99 in Unlimited.
The original 16-bit cumulative record format still limits representable times.
The timing of real checkpoint crossings and the end-of-run bonus need a
full-length run.

## Local MAME 0.256 results

Both archives passed attract, credit, Start, radio, driving, reset-vector
and display checks. The variation waits for a new Start press after mode
selection. Twenty-one scripted cases passed on the final packages.

| Case | Observation and limits |
| --- | --- |
| Mode menu | Compared 100 consecutive frames to a reference before steering. Counted five and fifteen bright stops, switched the arrows and confirmed entry to the radio. |
| Attract, two runs | Seeded distinct leading scores. Observed Classic, Unlimited, title, Classic and Unlimited. Checked the heading and all eight top-score digits. Inserted a coin on each type of page in separate runs, chose the opposite mode and compared both full tables. |
| Title | The attract test checks nine colored text cells during the title and their removal on return to driving. Inspected the oval placement in MAME. |
| Course, four runs | Checked the Classic car and original map dispatcher. Unlimited stopped at stage 9 with 56% of the course covered and stage 6 with 39% during a fork. The final-stage fixture reached the trophy at 100% after 210 ticks. Checked car coordinates, poses, trail cells, unconnected space and entry to ranking. |
| Initials, three runs | Seeded a qualifying score, entered three initials with the pedal, checked the stored letters and sampled the rendered transition in both modes. A coin during the blank interval led to the static menu. |
| Steering, two runs | Compared Classic and Unlimited at four speed settings with both steering directions. Checked each signed change and the total over 16 samples. Dirt and centered input retained stock displacement. |
| Credit counter | Real coin inputs gave COWREDIT 0, COWREDIT 1 and COWREDITS 2. Starting consumed one credit. All 11 cells cleared before HUD reuse. |
| Classic | The alternating-turn path loaded slots 0, 9, 17, 26, 34 and entered ending C. Peak speed was 293. |
| Unlimited, two runs | Opposite steering choices at every split reached the same 15 slots and entered ending index 0. Checked the physical half and preview at splits and both CPU path pointers during the tour. Peak speed was 333. |
| Scores | Inserted two distinct packed scores through game state 19, verified a 39,210-tick record and compared every byte of both 20-entry arrays across swaps. The test seeds game states and scores. |
| Traffic | At fixed depth 64, speed 200, the observed depth increments were 190,464 at 293 and 272,384 at 333. This is a 43% increase for that encounter. The test holds an actor at the same depth. |
| Handling, three runs | Compared the source-built original with Classic and Unlimited. With the high-low-high launch sequence, measured speed at frame offset 140 was 70, 52 and 47 respectively. A seeded re-engagement advanced the ratio index to 16 instead of holding 12. On dirt with repeated shifts, speed after 30 frames was 294 originally and 261 in both modes. |

The route tests hold the car in its lane and keep traffic at a distance
during the first acceleration. They advance road position through splits
and seed motion between checks. The map fixtures set the stage and road
position, then trigger a timeout or the last goal sequence. These tests
do not simulate an entire unassisted race. The restart test exercises the shared
engine path with pending shift state. Reproduce actual crashes and vary
pedal, shift and restart timing during cabinet playtesting. The tests do
not cover every sequence, complete endings, all Classic routes, service
diagnostics, audio fidelity or prolonged attract transitions.

## Before hardware use

Run the ROM and RAM service screens, input test, sound and cabinet output
checks. Play through both modes including game over, actual restarts,
initials, attract return, repeated same-row stages and full endings. Review
chip selection and pinouts, helper-region readers, stack margin, shared
writes, busy-frame interrupt and video deadlines, watchdog margin and
cabinet output safety at the original clocks. No EPROM release or deployment
to the installed MAME library has been made.
