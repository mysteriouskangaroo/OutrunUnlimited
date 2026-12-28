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
3D800-3FFFF contains FF fill. Helpers and text use 3D800-3EC35 inclusive,
5,174 bytes. All four main devices change. None of the sub devices change.

The final service table in main is 40A6 0469 3B8B B3CB 620A 75C3 6AEB 10FB.
The last four words are unchanged. The two-pass build and independent
source-only run produced the same program bytes. Local packaging preserved
all merged-set members, directories and non-program contents. MAME's stock
file identity warnings are expected for the four changed program chips.
The board's own code still computes and compares its service values.

Both Ghidra projects were imported from source-built images and annotated
through tools/SeedOutRun.java and tools/AnnotateOutRun.java. The original
has 27 main anchors, the variation 83, with one sub path anchor each plus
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

During mode selection the freeze at 6288 skips the brake clear at 62EC.
A stale brake flag can keep posting 8B while traffic samples remain active.
MenuSound clears 260774, marks the skid stopped at 26077C and zeros the
engine and traffic packet at 60900-60907. It pauses IRQ2 delivery via
6090A and calls the original 5748 routine once. This toggles bit 0 of
140005 through the port shadow and clears the sound queue. The opening
coin chime can be cut short. Credit accounting still runs normally.

After five existing blank ticks MenuReady enables delivery and queues
A4 once. Sending it immediately after reset can lose the cue during Z80
initialization. The jump at B3A6 skips the old radio sound commands and
keeps the surf playing. B410 ends the surf and 843C restores engine volume
during game startup.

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

## Scenery at forks

The loader at D9C6, foreground transition at DA5E and background
transition at DA8E originally tested the low byte of the branching row.
When the row and the tour ordinal had opposite parity the loader wrote
over the current scenery, leaving the next set empty. Stage 5 showed sky
above the flower fields. The same tile comparison failed for stages 4,
7, 8, 10, 13 and 15.

TileParity now returns the same parity used by DB40, DB8E and DC3E.
It preserves D0 for the two page table offsets and sets Z for the native
branches. During an Unlimited fork the foreground alternates between
FF07 and FF43 and the background between FF8D and FFBA. Classic and
attract still follow the branching row. The course slot selects the
artwork independently of these page choices.

## Score and live stage display

The two SCORE records at BC3E and BC4C start at 1100C4 and 110144.
The score formatter at 7398 now targets 11014E. These three destinations
move left one tile, leaving 11015E and 110160 blank before RACE.
The numeric format, score calculation and ranking pages are unchanged.

During Unlimited states 9 through 16, DrivingBadge reuses the score
badge renderer at 110CFA. The first mark is centered on scanline 210.
The starting icon uses black pens for all 15 marks. After a checkpoint,
the marks use the count at 60614. State 13 sets that count to 15 at
the finish. Keep high text priority on every quadrant without overlay
strokes. A shadow can darken red strokes on the other quadrants.
Classic retains its original 8B52 route tiles.

## Unlimited stage marks

60614 holds the completed ordinal captured at the checkpoint object
(4812). The next road can be loaded before the gate, so a timeout in
that interval leaves the previous count intact. D2F4 stores that count
in bytes 10 through 13 of the new score. A nonzero finish time written
by D57E sets the count to 15. Native insertion and table exchange move
the whole 14-byte record. Classic still calls 8B68 for its four route
characters. The initial four spaces are outside the 0 through 15 range
and leave the factory rows blank.

D0D8 changes the Unlimited column heading to STAGES and skips copying
count bytes into the text layer. The ranking and attract paths share the
same display. After each row animation completes, the first visible index
at 60426 selects the start of a seven-record window. The badge combines
existing quadrants with up to four short strokes per row. The marks run
down the five columns in groups of one through five. 60615 tracks use of
the temporary palette. 60616 through 6061F save the three text and two
sprite colors restored on exit.

The 97E4 hook lowers palm priority only during ranking and appends strokes
after the native sprite copy. Bank 0 offsets 002A and 0009 supply three
pixels in pens 3 and 6 respectively. See the [MAME sprite
decoder](https://github.com/mamedev/mame/blob/master/src/mame/sega/sega16sp.cpp)
and [priority comparison](https://github.com/mamedev/mame/blob/master/src/mame/sega/segaorun.cpp).
The score scene used 88 native entries in the seeded run. A maximum
of 28 extra entries leaves room for the terminator. The guard skips a
row if fewer than four slots remain before slot 127. The original object
count and collision list exclude the badge strokes. Check sprite timing,
priorities and the single-scanline marks on a physical board.

## Returning from grass

BFDC clears the wheel flags at 60B1A and recomputes them from road width
and car position. The driving object at BF68 calls 6288. At 6590 the
first paved tick already gets the normal filtered throttle. On dirt,
67EE quadruples rev loss while 6448 limits the unbraked drop in road
speed to two units per tick. The revs saved at 6838 can thus imply a
much lower speed than 646A permits. At full throttle, road speed can
keep falling for many ticks while the engine catches up.

ShiftFrame at the 63A0 hook remembers whether any wheel was off the road
in byte 60738, immediately after the inactive scores. Mode confirmation
clears the contact word. The first fully paved tick clears both bytes.
In live Unlimited the new 6448 hook counts qualifying unbraked grass
ticks in 60739. Every fifth tick raises the loss limit from two to three.
The native 6458 comparison still bounds the loss by the engine deficit.
Braking retains its original limit of eight. Classic retains two and eight.

The Unlimited final drive uses 0594 hex and the 16.16 speed ceiling is
01400000 hex. At 239 whole revs the conversion gives 320 km/h. Matching
the ratio to the cap avoids a surplus of revs that would delay grass
deceleration at full throttle.
In live state 12 with the engine engaged and no skid or spin, the helper
raises deficient revs only to the minimum consistent with the current
integer speed and ratio, subject to the native rev ceiling. It leaves
260068 and 26079C alone. A shift still consumes one tick. The original
63B2 throttle comparison and 6A10 brake calculation run immediately,
without carrying a dirt delta through the shift.

For each of 32 stock ratios and the Unlimited final ratio, a separate
arithmetic check covered speeds 0 through 320. For all 10,593 pairs the
unclamped inverse met the target and the preceding whole rev fell short
for positive targets. When the result exceeds 316 the native ceiling
takes precedence. Review the two unsigned divisions on the transition
tick as part of hardware timing checks.

## Inside line through the fork

B85A calls 868E to dispatch the split and loads curve radius and direction
at B95E. The common fork table at 1DFB0 describes two opposite bends of
radius 61. On the sub CPU the dispatcher at 180C sends road controls
5 and 8 through 18DE, which subtracts the road offset at 1912. Normal
control 3 uses 1968, which adds it at 199A. Main BF7C already reverses
lateral drift on the right half. In Rev B, 6470 calls 6ABA to advance
the car using the unreflected X, giving the outside line an advantage
on both right-arm bends.

At 6ACC, CurvePosition reflects negative X in the distance calculation
during live split phases 1 through 7. The side comes from physical X,
independent of the next asset slot. At 88FC the road rejoins, the
coordinate system changes and phase 8 resumes normal handling. The
five scripted endings also start with road control 5 at 8A04, after
which 8A4E takes the game out of live play. Those paths are excluded.
The speed register, grip, collision coordinates and steering are unchanged.

## Ranking exit and steering

After initials, the original B700 transition could blank partway through
a frame. B20E could reveal the new grid while traffic and road data were
still being initialized. The exit waits for 7DDA, clears display bit 5 of
60B6F and writes the shadow to 140005, the port also written by 7CA0.
The countdown at 60608 keeps the display off through eight attract ticks.
Credits are still polled. Menu entry gives the road generator five ticks
to leave the screen before revealing the blue page. Verify the two extra
port writes and raster timing on a board.

C280 receives the signed steering displacement after the original speed
and curve adjustments. Live Unlimited with both wheels on pavement adds
one sixth of that displacement. Signed remainders carry in 6060A.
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

## Stage and finishing times

In Rev B, IRQ4 calls 7F12 once a frame. During state 12, 7F38 counts
frames by row. The separate display clock at 7F58 advances a second after
64 frames. The record conversion at 806C mixes 3,600 frames per minute
with 64 per second. The checkpoint code at 9028 passes the previous row
to 8174, but 81C6 reads the running fraction from 60B50. The row changes
at 89C2 before the checkpoint object posts its event at 4812.

Both modes now clear three words at mode confirmation. The live HUD at
817E counts active frames in 6060C. At 4812 a single word move captures
that count in 6060E. The difference from the previous stamp goes to
60610. The checkpoint banner at 8174 reads that frozen interval. The
live display subtracts 6060E, so the first leg starts at GO and later
legs start at the previous gate, even when consecutive stages share a row.
The split subtraction works across a 16-bit wrap.

MAME 0.256 segaorun.cpp uses a 25,174,800 Hz clock divided by four,
400 pixel periods per line and 262 lines per frame. DrawClock truncates
to whole hundredths after converting the entire interval. One frame is
104800/62937 hundredths. For unsigned N the code adds N to the integer
quotient of N times 41863 divided by 62937. The multiplication fits
32 bits and the quotient fits 16 bits. The next division uses the entire
32-bit result. The clock samples once per frame, about 16.65 ms.

In the pre-fix Unlimited run the first row switched at frame 866 of
play. The gate posted at 882. When the game drew the banner two frames
later, the new row was already 18 frames old. The old calculation took
13 seconds from the first row and 28 hundredths from the second. The
new calculation takes all 882 frames and displays 14.68 seconds.

B4A8 places LAP and RACE in the two HUD rows formerly used by the LAP
logo. Both clocks start at zero. The live display draws the current
interval at 1100EE and all active frames at 11016E. The switch to state
13 at 8A4E stops both when control passes to the scripted ending. The
later animated drive under the goal sign adds no race time.

D58E sums the five raw frame totals on completion. Each frame contributes
to exactly one row, including repeated Unlimited rows. The stored sum
and RACE therefore measure the same interval. DrawClock converts the
whole count once for both displays. Adding already truncated lap digits
could lose hundredths. Both displays have a second minutes digit. The
unsigned record word holds up to 65,535 frames (18:11.26). Check the
cost of rendering the second clock in IRQ4 on hardware.

A local MAME timing probe sampled the interval from the frame-counter
read at 7F12 to the next state read at 8216. Across 400 early gameplay
frames with both clocks, the interval took 246 to 259 microseconds of
emulated time. This includes the existing row bookkeeping. It measures
only that part of IRQ4. See the [timing suite](PERFORMANCE.md) for the
broader CPU, input, buffer and sound measurements under load.

## Final lap and time bonus

State 13 at B586 copies the last interval into 60610 without raising a
checkpoint event. It draws FINAL LAP at 1103C6 with the time at 1103DA.
The panel remains during the initial delay, tally and final pause. At
9A64 the caption clears with the bonus text. The frozen upper clocks
stay visible until the transition to the map.

Rev B uses B736 to count down the word at 60864 through zero and reload
from 60862. On completion B586 overwrote the phase, and 9ABC estimated a
fraction by combining the five old lap counters. Those counters used
64-frame seconds and had no reliable correspondence to the countdown.
In Unlimited, multiple stages also share each row.

FinishClocks saves the remaining tenths digit in 60612 before the reload.
For the normal reload of 30, phases 0 through 2 pay zero tenths, 3 through
5 pay one, and 27 through 30 pay nine. The formula truncates ten times
the phase divided by the reload and caps the digit at nine. A zero reload
gives zero tenths. A separate MAME probe re-entered state 13 with all
31 normal phases at 39 seconds and verified each resulting tally.
The original BCD seconds join that digit at 9AB8.
9AF6 still builds the tally at 60BDA. The award loop at 9A2C used to pay
even on the last zero frame. Now only positive tenths call 9A8A. The
display still reaches zero and the original exit sentinel is preserved.
The gameplay countdown and checkpoint awards, including Unlimited's
saturation at 99, retain their previous behavior.

## Local MAME 0.256 results

Both archives passed attract, credit, Start, radio, driving, reset-vector
and display checks. The variation waits for a new Start press after mode
selection. Thirty-five scripted cases passed on the final packages.

| Case | Observation and limits |
| --- | --- |
| Live HUD, both modes | Checked SCORE, 99,999,999, the two clear cells and RACE for 416 frames per mode. Sampled all 45 mark pixels for all 16 seeded counts in Unlimited. Checked Classic route tiles, two live gates and the final Unlimited count in separate scenarios. |
| Scenery | Compared all decoded foreground and background rows in seven pages per stage with the active tile RAM. Observed both page selectors in all 14 forks from each side, plus four Classic forks. Also reviewed screenshots after each Unlimited transition with the split scrolling normally and the middle of each leg skipped. |
| Mode menu | Compared 100 consecutive frames to a reference before steering. Verified the 293 and 320 speed labels, counted five and fifteen bright stops, switched the arrows and confirmed entry to the radio. |
| Menu sound, both choices | Inserted a coin with the brake flag set and active PCM voices, including a run with 8A and 96 added to the sound queue. Checked for stray voices every visible menu frame, both surf channels after startup, one A4 through radio, and restored engine volume and active PCM during driving. These checks read registers with host audio disabled. |
| Attract, two runs | Seeded distinct leading scores. Observed Classic, Unlimited, title, Classic and Unlimited. Checked the heading and all eight top-score digits. Inserted a coin on each type of page in separate runs, chose the opposite mode and compared both full tables. |
| Title | The attract test checks nine colored text cells during the title and their removal on return to driving. Inspected the oval placement in MAME. |
| Course, four runs | Checked the Classic car and original map dispatcher. Unlimited stopped at stage 9 with 56% of the course covered and stage 6 with 39% during a fork. The final-stage fixture reached the trophy at 100% after 210 ticks. Checked car coordinates, poses, trail cells, unconnected space and entry to ranking. |
| Initials, three runs | Seeded a qualifying score, entered three initials with the pedal, checked the stored letters and sampled the rendered transition in both modes. A coin during the blank interval led to the static menu. |
| Steering, two runs | Compared Classic and Unlimited at four speed settings with both steering directions. Checked each signed change and the total over 16 samples. Two additional seeded radius-45 bends checked steering at top speed without braking. Dirt and centered input retained stock displacement. |
| Credit counter | Real coin inputs gave COWREDIT 0, COWREDIT 1 and COWREDITS 2. Starting consumed one credit. All 11 cells cleared before HUD reuse. |
| Classic | The alternating-turn path loaded slots 0, 9, 17, 26, 34 and entered ending C. Peak speed was 293. |
| Unlimited, two runs | Opposite steering choices at every split reached the same 15 slots and entered ending index 0. Checked the physical half and preview at splits and both CPU path pointers during the tour. Peak speed was 320. |
| Stage marks | Inserted a partial score, then seeded all counts from 0 to 15. Checked all three pixels of every mark, including seven simultaneous four-stroke badges. Verified both headings in attract, a completed Unlimited record and the Classic route bytes. |
| Fork speed, two runs | Drove seeded right and left forks in both modes. At 278 km/h on the right, the first bend advanced 114,536 units inside and 106,196 outside. The return bend advanced 61,994 inside and 53,654 outside. These are 16.16 road increments at 26006C. Also checked a negative X sample on an ordinary curve. |
| Finish, three runs | Seeded the last road, frame totals, previous gate and countdown. Traced each bonus award through the actual packed-decimal score addition, separately from driving points. Classic paid 399 tenths and saved 3:31.80. Unlimited paid 391 and saved 10:52.90. These matched the frozen RACE clocks. The zero case paid nothing. FINAL LAP lasted 1,042, 1,026 and 244 frames respectively. |
| Stage clock, two runs | Seeded positions before the forks, held speed and lane, and let both CPUs run through the checkpoint objects. Compared both HUD clocks between gates against MAME's screen period. Verified frozen banners at 6 and 68 frames after the second gate. Classic showed 1:13.00 and 0:15.65, including a live rollover from 0:59.99 to 1:00.01. Unlimited showed 0:14.68 and 0:15.68 on successive entries in row 1. |
| Scores | Inserted two distinct packed scores through game state 19, verified a 39,210-tick record displayed as 10:52.90 and compared every byte of both 20-entry arrays across swaps. The test seeds game states and scores. |
| Traffic | At fixed depth 64, speed 200, the observed depth increments were 190,464 at 293 and 245,760 at 320. This is a 29% increase for that encounter. The test holds an actor at the same depth. |
| Grass exit, both modes | Held the road position and moved the car across the actual wheel thresholds. Tested low and high gear, one wheel out with a pending shift, coasting and braking. Over 40 frames on grass Classic fell from 289 to 249 and Unlimited from 320 to 276. On pavement they gained 10 and 11 respectively over 30 frames at full throttle with no further drop. |
| Handling, three runs | Compared the source-built original with Classic and Unlimited. With the high-low-high launch sequence, measured speed at frame offset 140 was 70, 52 and 48 respectively. A seeded re-engagement advanced the ratio index to 16 instead of holding 12. On dirt with repeated shifts, speed after 30 frames was 294 originally, 261 in Classic and 258 in Unlimited. |

The route tests hold the car in its lane and keep traffic at a distance
during the first acceleration. They advance road position through splits
and seed motion between checks. The map fixtures set the stage and road
position, then trigger a timeout or the last goal sequence. These tests
do not simulate an entire unassisted race. The restart test exercises the shared
engine path with pending shift state. Reproduce actual crashes and vary
pedal, shift and restart timing during cabinet playtesting. The tests do
not cover every sequence, all endings, all Classic routes, service
diagnostics, audio fidelity or prolonged attract transitions.

## Before hardware use

Run the ROM and RAM service screens, input test, sound and cabinet output
checks. Play through both modes including game over, actual restarts,
initials, attract return, repeated same-row stages and full endings. Review
chip selection and pinouts, helper-region readers, stack margin, shared
writes, busy-frame interrupt and video deadlines, watchdog margin and
cabinet output safety at the original clocks. This build remains local.
It has no hardware clearance and has not replaced the installed archive.
