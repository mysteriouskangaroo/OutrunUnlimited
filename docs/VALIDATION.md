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
3D800-3FFFF contains FF fill. Helpers and text use 3D800-3DD21 inclusive,
1,314 bytes. All four main devices change. None of the sub devices change.

The final service table in main is BA87 5AAD FF74 89DE 620A 75C3 6AEB 10FB.
The last four words are unchanged. The two-pass build and independent
source-only run produced the same program bytes. Local packaging preserved
all merged-set members, directories and non-program contents. MAME's stock
file identity warnings are expected for the four changed program chips.
The board's own code still computes and compares its service values.

Both Ghidra projects were imported from source-built images and annotated
through tools/SeedOutRun.java and tools/AnnotateOutRun.java. The original
has 27 main anchors, the variation 40, with one sub path anchor each plus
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

The Unlimited slots in decimal are 0, 8, 9, 16, 17, 18, 24, 25, 26, 27, 32,
33, 34, 35 and 36. The physical fork side remains live for the road halves.
Palette and tile previews use the upcoming slot minus eight. On entry, the
main CPU publishes the real slot and a bounded row. Repeating a row invalidates
the sub CPU's saved row so it reloads the path. Foreground, background and
tile clearing alternate by ordinal. Map history represents a legal path to
the current node because the original map has only four fork records.

Row counters keep aggregate time. Repeated rows reset their HUD lap and
preserve the last lap for checkpoint display. Long-run records have a second
minutes digit. A BCD time award crossing 99 saturates at 99 in Unlimited.
The original 16-bit cumulative record format still limits representable times.
The timing of real checkpoint crossings and the end-of-run bonus need a
full-length run.

## Local MAME 0.256 results

Both archives passed attract, credit, Start, radio, driving, reset-vector
and display checks. The variation waits for a new Start press after mode
selection. Nine scripted cases passed on the final packages.

| Case | Observation and limits |
| --- | --- |
| Credit counter | Real coin inputs gave COWREDIT 0, COWREDIT 1 and COWREDITS 2. Starting consumed one credit. All 11 cells cleared before HUD reuse. |
| Classic | The alternating-turn path loaded slots 0, 9, 17, 26, 34 and entered ending C. Peak speed was 293. |
| Unlimited, two runs | Opposite steering choices at every split reached the same 15 slots and entered ending E. Checked the main track and sub path pointers for each stage. Peak speed was 333. |
| Scores | Inserted two distinct packed scores through game state 19, verified a 39,210-tick record and compared every byte of both 20-entry arrays across swaps. The test seeds game states and scores. |
| Traffic | At fixed depth 64, speed 200, the observed depth increments were 190,464 at 293 and 272,384 at 333. This is a 43% increase for that encounter. The test holds an actor at the same depth. |
| Handling, three runs | Compared the source-built original with Classic and Unlimited. With the high-low-high launch sequence, measured speed at frame offset 140 was 70, 52 and 47 respectively. A seeded re-engagement advanced the ratio index to 16 instead of holding 12. On dirt with repeated shifts, speed after 30 frames was 294 originally and 261 in both modes. |

The route tests constrain position for full acceleration, advance road
position through splits and seed motion between checks. They do not
simulate an entire unassisted race. The restart test exercises the shared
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

