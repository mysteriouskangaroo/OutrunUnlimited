# OutRun Unlimited verification

## Build-time speed calibration

The [speed report](SPEED.json) records the earlier 333 km/h calibration and
an isolated 346 km/h trial. Only the value in
`src/outrun-unlimited/asm/top-speed.txt` changes between settings.
The build reads it before either CPU is assembled, generates speed.inc
for both passes and records the settings in verification.json. The tests
use the same setting and independently measure the applied speed and
lateral movement. Fixed traffic comparisons retain the reviewed speed
windows.

The original gear conversion at 6904 multiplies 239 whole revs by
6800 and discards eight low bits before swapping words and shifting
right four. The numerator for the divide at 6924 is therefore
`floor(239 * 6800 / 256) * 4096`. For a requested integer speed V,
divide that numerator by `ceil(V * 512 / 9)` and round down. This
selects the largest gear divisor that reaches V at 239 whole revs.
Skipping the initial truncation would select 1321 at 346 km/h, one
too high. The build checks both 238 and 239 revs.

For each lateral component, the build encodes V minus 293 in MOVEQ at
3F1D8. At the limit, PerDistance uses that number as the numerator of
both additional steering and outward movement, each divided by 293.
Below the limit, it uses the actual excess speed with separate signed
remainders. The positive signed byte
allows 1 through 127 extra km/h. The drive setting, cap compare, cap
store, grip immediate and menu digits are checked in the assembled image.

At BE4E the scoring code uses the integer speed divided by 16. The 21
words at BF3E end just before executable code at BF68. Above 335 the LEA
at BE58 points to a longer table at 3F400. The build checks every reachable
entry against the original awards, repeating the last BCD word 1250
above index 20. The top-speed test holds the starting road position,
suppresses traffic hits, uses pedal and gear inputs, and checks the
live final drive and 16 writes at BE64 at full speed.

Both packages reached the requested speed and passed the menu, scoring,
16 paired bend and two centered-wheel tests in MAME. The 346 km/h trial
used divisor 0528 and an extra 53/293 of each lateral step at full speed.
Maximum accumulated error was under 0.782 units for steering and 0.755
for outward force. The Classic observations matched across both builds.
The six timing cases on the default package matched the preceding
handling build for skipped sound service slots and byte counts. Neither
CPU missed an update.

Source-only builds also checked 294, 335, 336 and 420 km/h. These
cover both encoding limits and the change in scoring tables. Only the
333 and 346 settings received emulator checks in this comparison. The
full gameplay and timing suites target 333. The faster trial is isolated
from the regular local package and the installed MAME archive.

Source-only checks of the revised drift code also passed at 294, 335,
336, 346 and 420 km/h. The 333 km/h build is the one tested in MAME
with this change. The countdown build repeats those source-only
checks and verifies every byte from 3F440 through 3FFFF against the
333 km/h build. Even the largest score table ends before the new code.

## Stage 1 boards and Unlimited grip

The [sign tests](BILLBOARD_TESTS.json) cover the existing three early
Free Play signs and all seven later Diving School locations on the right.
The stage 1 scenery event at 1DF06 selects pattern 72. All seven blue
records in that pattern now use sprite 06 and palette 6C. The last
record appeared at road position 1267, one unit before the next event.
A faster pass in the previous build saw only the first six. The build scans all 15 road
lists for references to patterns 72 and 81, checks the original record
bytes and restricts the changes to the two artwork fields. Both modes
use the same list. Patterns 14, 4E and 67 retain sprite 09. The graphics
chip contents and collision bounds match the previous Free Play build.

The [handling tests](GRIP_TESTS.json) compare both lateral movements
against Classic on the same controlled road profiles. On the long
radius-61 sample at 333 km/h, the two full-lock steering totals have
magnitudes 2,182 and 1,964. Outward drift now totals 2,400 and 2,182,
up from 2,148 and 1,953. This gives the same relative outward push
as at 293 km/h, where 1,920 and 1,728 steering units oppose 2,112
and 1,920 drift units. The test checks both signed components against
the 293 km/h values and verifies the net direction at full lock.
These are fixed-profile tests
with the position held constant. Wheel feel needs a driving session.

## Previous handling, Free Play signs and traffic recovery

The [previous report](FREEPLAY_TRAFFIC.json) covers the source builds,
the local package, four handling cases, two curve comparisons, both
sign tests, eight traffic cases, six timing scenarios and the 36 default
gameplay cases. Older reports retain their original build identifiers.

The [steering checks](#ranking-exit-and-steering) compare Classic at
293 km/h with Unlimited at 333 km/h. For 16 short and long bend pairs,
the greatest accumulated differences from the distance-scaled target
were 0.884 lateral units for steering and 0.731 for outward force
(rounded up). With a centered wheel, all 774 Unlimited and 802 Classic
samples on the tested Stage 1 straights were free of unintended drift.

Three right-side signs on the opening beach road share one new five-size
sprite. The route table at E49C selects road 3C for slot zero. Following
the pointers at E528 and the scenery field at offset 20 gives the list
at 1DE3E. Only the event at 1DEB6 uses pattern 81 across the 15 playable
roads. The change at 3BD04 preserves the offset, handler and neighboring
objects. Sprite 06 was an unused duplicate of 09. It now points to 3F840,
with the same collision bounds as 09 and a separate palette at index 6C.
Sprite 09 and all other billboard placements remain intact.

The 120 by 80 face occupies 5EC40-5FEFF. The smaller faces occupy
3E748-3EE27, following the right-side beach sign. The 6,560 bytes fit
in blank space on the same four graphics chips. Independent extraction
confirmed that the two WHERES BEACH images match the prior build and
that the remaining graphics bytes outside the four spans are unchanged.
The Free Play test drives the normal scenery stream, positions the car
on the right, suppresses traffic contacts and checks the three signs,
five zoom descriptors, colors and collision bounds.

The graphics region still contains about 19 KiB of aligned FF runs
of at least 256 bytes, spread over four banks. The largest such run is
4,980 bytes. Any future sign needs its own check for sprite references,
bank boundaries, descriptors and palette use.

### Timing on the previous handling package

The six timing cases matched the reviewed input response and registered
no late CPU updates. All 66,377 transmitted bytes reached the sound CPU
in order, with a peak delivery time of 12.20 microseconds. The Unlimited
drive missed one service opportunity at frame 77, up from zero in the
reviewed drive. A second trace showed the two writes were 8.133 ms
apart with the command queue empty and the car at 27 km/h. The drive
peak was 8.528 ms. None of the 3,920 transmitted bytes were lost.

The Unlimited tour missed 27 opportunities, down from 28. Command wait
peaked at 220.2 ms during the Stage 9 fork, up from 123.1 ms. Two 8A
commands entered the queue in update 6505, bringing it to five entries.
The second left at 6518. Both runs passed the existing limits. These
checks cover register writes and queue timing with host audio disabled.

## Coin sound and mode selection

The [coin sound report](COIN_SOUND.json) records the preceding build.
The menu audio scenarios check both the opening coin and a second coin
against the FM chip writes. The earlier build played only two of the 14
channel 7 key-ons before reset. In both mode tests each coin now produces
14 key-ons spanning 25 video frames. Host audio was disabled.

In that coin sound build the IRQ4 window grew by 4.6 microseconds at its peak in both modes.
The timing runs recorded the same input response as the reviewed build,
no late updates and no additional missed sound slots.

## WHERES BEACH signs

The [billboard report](BILLBOARDS.json) records the preceding graphics build.
The source-only rebuild matched both CPU images for each tree. The MAME
smoke test, six timing checks, 36 gameplay cases and dedicated sign test
passed. The sign test stages patterns 17 and 33 together, checks their
original offsets and collision bounds, then adjusts depth and spacing to
capture both faces. It checks all five sizes per side and the live palette.
This is a scripted rendering check. The installed ZIP and earlier extended
test results below describe the earlier traffic revision.

All addresses are hexadecimal. The build scans 230 scenery patterns and
two fixed object lists. Left-side patterns 17 and 18 use sprite 23.
Right-side pattern 33 uses sprite 2A with a new size table at 3F800-3F831.
Both use palette 50. The two faces occupy 60000-61747 and 3D000-3E747
in the logical sprite region. An independent comparison of the repacked
graphics against the supplied archive found no changes outside those ranges.
The source art is in src/outrun-unlimited/asm/wheres.pixels. The three most
distant sizes simplify the text to strokes.

## Reference reports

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
3D800-3FFFF contains FF fill. Helpers and text use 3D800-3F207 inclusive,
6,664 bytes. The demo angle and countdown code adds 456 bytes at
3F440-3F607, beyond the optional speed table. The nine-digit score
routines occupy 474 bytes at 3F880-3FA59, after the two sign tables.
All four main devices change. None of the sub devices change.
The sound program in epr-10187.88 uses its existing 32 KiB socket.
Source-only builds assemble and verify a 24-byte Z80 overlay. Local
packaging checks the original handlers and free space before applying
the overlay to a temporary copy. The immutable source stays untouched.

The current service table in main is 164E D798 E0DE 1252 620A 75C3 6AEB 10FB.
The last four words are unchanged. The two-pass build and independent
source-only run produced the same program bytes. Local packaging preserved
the merged archive layout and every unrelated file. MAME reports identity
warnings for the five changed program chips and four sprite chips.
The board's own code still computes and compares its service values.

Both Ghidra projects were imported from source-built images and annotated
through tools/SeedOutRun.java and tools/AnnotateOutRun.java. The original
has 27 main anchors, the variation 138, with one sub path anchor each plus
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
140005 through the port shadow and clears the sound queue. In the prior
build this reset interrupted the recently started coin effect.

IRQ4 calls PollCoinSound at 7D22. The native switch handler at 6DE0
increments 607C2 at 6E78 once per physical coin before applying pricing.
The counter follows the palette save area and clears at cold boot.
After both slots have been processed, a partial payment still sounds
immediately. Service credits and free play do not increment the counter.
When a credit will open the menu, the counter survives the sound reset.
The title page normally finishes its countdown, so its coins sound
immediately except during the last 15 ticks. IRQ4 resumes at BD3E
and returns to the regular service input poll at 7D2A.

After five existing blank ticks MenuReady enables delivery and queues
A4 once. Sending it immediately after reset can lose the cue during Z80
initialization. Once the menu is visible and 6090A is enabled, IRQ4
queues one 84 per pending coin through 56C6. IRQ2 delivers it through
the ordinary packet stream. The jump at B3A6 skips the old radio sound commands and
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
The score starts at 11014E. Scores through 99,999,999 still use 7146.
A ninth digit extends the field through 11015E, leaving 110160 blank
before RACE. In this case the formatter shows all eight low digits,
including zeros. It also serves the seven visible rows and YOUR SCORE.

In both modes 7340 adds the packed award at 60880 to the eight digits
at 60884. Traffic passes, driving and the finish bonus all use this path.
Rev B replaced the total with 99,999,999 on carry. The hook at 735E now
increments 607C8 on carry, saturating at 999,999,999. The peak has a
matching digit at 607C9. Race setup clears both at 840A. The two bytes
follow the countdown cache and precede the 60800 work area.

Each 14-byte row keeps its leading digit in the fourth space after
three initials, encoded as 20 hex plus the digit. The supplied factory
rows already have 20 at offset 7. D0B8 reads offsets 4 through 6.
D320 compares the leading bytes first, then the packed longwords as
unsigned values. A tie keeps the new entry above the older one.
Row shifts, mode swaps, record times and route or stage data retain
their original offsets.

The service screen stores the high digits for top and low scores in
67840 and 67841. The RAM checksum at 82C4, mirror at 7E6E and service
clear at 1937C cover both bytes. The full score contributes to the
64-bit binary total at 67830. After 19656 divides by the game count,
AuditAverage splits off the high digit before using the Rev B converter.

The audit scenario directly calls the packaged routines in MAME with
seeded registers and RAM. It checks the exact carry from 99,999,990
plus ten, first and last place ties, a full table, YOUR SCORE, reset
and eight operator entries totaling 5,587,654,320 points. The top, low
and truncated average are 999,999,999, 100,000,000 and 698,456,790.
The test does not navigate the physical service controls.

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
In live Unlimited, the 6448 hook now permits 3.036 km/h of loss per
unbraked grass update, exactly 1.20 times the previous 2.53. The
integer limit starts at three. When the engine deficit is at least
three, add nine to the signed remainder at 60739 in units of 1/250.
At 125 or above, subtract 250 and allow four units of loss. BVS
also catches sums of 128 through 133 that wrap the signed byte.
The carry stays in the range -125 through 124.

The MAME high-gear case lost 61 km/h over 40 video frames, up from 51.
A second case held the speed input high to sustain an engine deficit
for 56 updates. It checked every integer drop and signed remainder,
including both rounding branches. The cumulative loss was 170 units
with four parts in 250 left over. This latter case reseeds speed and
does not measure a natural coast.
The native 6458 comparison still bounds the loss by the engine deficit.
Braking retains its original limit of eight. Classic retains two and eight.

The default Unlimited final drive uses 055C hex and the 16.16 speed ceiling is
014D0000 hex. At 239 whole revs the conversion gives 333 km/h. Matching
the ratio to the cap avoids a surplus of revs that would delay grass
deceleration at full throttle.

In live state 12 with the engine engaged and no skid or spin, the helper
raises deficient revs only to the minimum consistent with the current
integer speed and ratio, subject to the native rev ceiling. It leaves
260068 and 26079C alone. A shift still consumes one tick. The original
63B2 throttle comparison and 6A10 brake calculation run immediately,
without carrying a dirt delta through the shift.

For each of 32 stock ratios and the Unlimited final ratio, a separate
arithmetic check covered speeds 0 through 333. For all 11,022 pairs the
unclamped inverse met the target and the preceding whole rev fell short
for positive targets. When the result exceeds 316 the native ceiling
takes precedence. Review the two unsigned divisions on the transition
tick as part of hardware timing checks.

## Traffic in Unlimited

Only live state 12 in Unlimited uses the new rules. At 4B58 the controller
reads the count at 60B30. The arcade difficulty switch and course table at
E3FA still set the ceiling at 60BD2 via 846E. The allocator at 4B80 still
owns eight records. Classic and demo play keep one opportunity every
32 updates. Testing the low five bits for zero is equivalent to testing
whether bit 5 changed on increment.

TrafficPace at 3EDEA uses the controller counter at +1E. At speed V
of at least 180 km/h and G completed gates, the gap between attempts in
updates is 36 - G + floor(max(333 - V, 0) / 4). A divided fork adds
eight updates while only one arm is visible. Below 180 the counter
resets. A blocked spawn consumes its opportunity. The additional live
ceiling is 3 + floor((V - 160) / 32). Ordinary braking leaves existing
cars in play.

### Recovery after contact

A collision can reduce the player's speed below that of existing traffic.
The depth update at 4F0C uses relative speed, so distant cars can linger
near depth one. The old timer could allocate a second car beside one of
these as the player accelerated. In the stage 2 two-hit replay the car
in slot 84 and a fresh car in slot 83 both occupied depth one by frame
600. Three cars reached depth 64 or closer together at frame 1,052.

The call at 5188 preserves the speed store to 26079C. TrafficHit at
3EFA8 restarts a 180-update countdown in byte 6073F after a live
Unlimited traffic impact. ResetTraffic clears it on mode confirmation.
RecoverTraffic at 3EFD8 keeps clearing the spawn interval below 230 km/h.
While slow with at least three cars, it can release the farthest car if
it is receding at depth one or two. This uses the same state changes
as the no-points exit at 5202. The routine reads the first entry in the
depth-sorted list at 60940 and checks the traffic handler before release.

At or above 230 km/h, the first 45 updates block all new cars. Through
update 120, at most one existing car can be present before adding a
second. Through update 180, at most two can be present. A car at depth
eight or less blocks another arrival during either refill period. The
normal speed, checkpoint and DIP limits still apply. Falling below 230
pauses the countdown. A second impact restarts it. These limits control
new allocations and leave nearby cars moving normally.

Two MAME cases seed the first split and hold a line in stage 2. They
adjust only the lateral collision comparison to select one or two hits.
Traffic and acceleration run under game control after the checkpoint.
Both runs reach 141 km/h after contact. At most two cars are at depth
64 or closer from the first hit through two seconds after recovery.
In the two-hit run, the first new car after the second hit arrives at
frame 826 instead of 576, and full pacing resumes at frame 961.
These cases also require subsequent spawns and speed above 300 km/h.

### Spacing cars already in play

After a rear impact, faster traffic can pull away from the player and
catch up to slower cars, even with no new arrivals. During recovery only,
3EFD8 calls SpaceTraffic at 3F0CC. It walks the previous depth-sorted
list at 60940 in groups of three, starting with the group nearest the
player. When the nearest depth is at most twice the farthest, the car
farthest ahead gets a minimum speed of the nearest car's speed plus
8 km/h, capped at the usual maximum cruise speed of 231. The rule
only raises speed. The normal speed adjustment at 50BC eases the car
back to its cruise target. The spacing pass leaves positions, lane
targets and the existing spawn timer alone.

The three-car replay seeds depths 476, 355 and 255 in adjacent lanes,
then triggers a single rear impact and lets the game control the cars.
The smallest nearest-to-farthest depth ratio while all three were at
depth 32 or greater rose from 1.31 to 1.81. The test rejects ratios at
or below 1.5 in that replay. It cannot guarantee an open lane in every
situation. An earlier experiment also applied the rule before a hit and
reduced the opening drive's five-car coverage to 234 frames. Limiting
it to recovery restored 254 frames with the original 250-frame minimum.

### Forks and lane changes

A hidden car previously skipped movement at 4E58 while staying allocated.
Meanwhile the display list counted fewer cars, so the controller could
add more. When 8942 cleared the split flag, several could reappear in one
update. TrafficArm at 3EE8E uses the original comparison of bit 6 and
the physical fork selection. A hidden car takes the no-points release at
5202. New cars on a divided fork use the selected half via the parity
test at 4BF6. The choice of the next course slot stays independent.

TrafficLane at 3EEB4 preserves the two-sided blocking response at 4EC0
and the four-unit steering step at 4EDC. In Unlimited it inhibits a new
target while the car is already moving laterally or has reached depth
64 on the approach to 512. Existing moves can finish. At depths 16 to 19,
a car may start a voluntary move if the player has reached 230 km/h,
the road is outside a split and no other listed car is at depth 8 to 48.
The low five bits of its existing cruise speed must be less than the
completed gate count. The car spends its one decision at CheckLaneGap,
even when another car blocks the move. Bit 0 at offset 35 records this
until the next allocation clears the word at 34 (4BCC). The first stage
admits 0 of 32 speed samples and the last admits 14 of 32 before the
clearance checks. Actual lane changes depend on spacing and speed.
StockLane at 3EF1E inlines the original signed speed correction of up
to two units per update for Classic and demos.

The [previous traffic checks](FREEPLAY_TRAFFIC.json) ran 520 lane and 155 spawn cases
per mode. Three additional runs seed a steering line, speed and timer,
suppress traffic hits and skip the middle of each road. The game controls
the traffic records, checkpoints and all 14 forks. The two fixed speeds
use matching 4,450-frame samples over stages 11 to 15. The third case
slows to 245 km/h after merges and accelerates back to 333 on longer
samples. A pass measures the actor crossing depth 512. Several passes
can still coincide, and the tests cannot guarantee a clear lane.

The matched samples recorded 41 passes at 260 km/h and 96 at 333 km/h.
The variable-speed run recorded 50 over 4,100 frames. Across all three
runs, no increase in the listed traffic count exceeded one car from
the first frame of phase 8 to four frames later. None of the lane-target
writes started at depth 64 or closer. The 260, 333 and variable runs
observed 7, 33 and 10 voluntary moves respectively across the sampled
course. The game suppresses voluntary moves during forks. These observations are specific to the test
lines and speed profiles.

## Inside line on ordinary corners and forks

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
The inside-line calculation leaves speed, grip, collision coordinates and steering alone.

The previous distance calculation counted the separation between roads
as part of the line through a turn. With the road center at 770, the
opening bend gave a centered car a factor of (61 + 19) / 61. The return
bend originally gave (61 - 19) / 61. Correcting only the return left
the opening bend too short. Both modes now pass abs(X) minus 260314
to the normal signed divide on both bends. TurnSign at 3DCFE accounts
for the direction. Nonpositive offsets return to 6AE2. The straight
path still bypasses the entire corner calculation at 6AC8.

During live driving, PavementLimit at 3EDA2 caps the positive offset
before integer division. For a joined road the tire test at C0D4 uses
the current width at 260314 plus 260, less 48 for tire clearance.
For a divided road C122 uses 212 beyond the inside road center, giving
the same outer limit of width plus 212. During split phases 1 through 7,
ForkLine has already removed the center displacement, so the limit is
212 on either arm. Only the travel calculation uses this capped value.
Steering, collision and wheel contact still read the actual position.
With 40-unit steps the final band starts at or just before the edge.

For positive offsets, InsideProgress at 3ED38 repeats the native signed
division by 40, radius adjustment and integer scaling. Only a factor
above the straight value at E2EE in live state 12 earns the extra 25%.
Both modes use the same sample of road speed for both products. With
C the center increment and N the native increment, the new value is
N + floor(max(N - C, 0) / 4). Scaling after multiplication retains
quarter units in the 16.16 result to within one low bit. The helper
saves and restores D1 and rejoins the existing store at 6AFA.

For a 120-unit inside line at radius 61 and 278 km/h, C is 84,234 and
N is 88,126. The revised increment is 89,099. The corresponding outside
line still advances 80,064. An extra 973 per update can improve progress
without changing the whole update on which a short bend ends.

The extended tests hold speed at 278 km/h by replacing only the speed
write at 646A and place the car 120 units inside or outside. They count
all 6AFA advances through the two complete bends of the first fork.
Each bend took 72 updates inside and 79 outside on both arms in
Unlimited. The Classic right inside run also took 72 updates on each
bend. One update is two video frames. These are measured durations
with seeded lines. The game has no fixed turn timer.

A separate Unlimited run repeated the four inside and outside fork
cases at 333 km/h. With the same 120-unit offsets, each arm took 61
and 59 updates inside, 67 and 66 outside. Over both bends the inside
line saved 13 updates (0.43 s). This measures the whole difference
between lines, including the original cornering effect.

The [curve comparison](CURVES_TESTS.json) exercises the actual 68000
calculation through read taps. At 100, 278 and the respective mode cap,
it compares signed offsets of 0, 80 and 180 in either direction on radii
45, 61 and 100. For both turn directions the normal road and the left
and right branches at separations 300 and 770 produced the same increment
for the same relative line. This gives 450 samples per mode.

The same fixture also walks all 15 live slot records and the shared fork
stream. It tests the radius and direction from each of 154 curved sections
(77 radii, from 39 to 316) and the two fork bends at 278 km/h. With the
baseline samples this totals 1,570 increments per mode. Even the shortest
section, 19 distance units in stage 15, uses the same calculation. The
fixture exercises the arithmetic with seeded inputs, not full course runs.

Another 440 checks per mode bring the total to 2,010 per mode. These use
both turn directions, radii 39 and 316, eight road widths and both fork
arms. They compare the last paved increment with six positions past the
edge at constant speed, and check that outside travel remains unchanged.
At width 27 the last paved offset is 239. The first tire crossing at 240
would otherwise earn an extra step.

A separate MAME spot check placed the car on both sides of a divided
road at width 450 in each mode. With the normal wheel routine active,
60B1A showed both tires on pavement at offsets 211 and 212 from each
road center, one off at 213 and 260, and both off at 261.

The signed divide at 6AE2 or 3ED38 truncates toward zero in steps of 40 lateral
units. At 39 units either side ties the center. At 40 and 120 units the
inside beats the corresponding outside on every curve. The radius-316
bend at position 211 on stage 15 is the only one where 40 units inside
ties the center after integer scaling. At 120 inside it beats the center.

## Level road at stage entry

The main CPU at B8A6 checks whether the sub CPU is still processing
a height profile in 260066. Rev B advances the event pointer even when
the request could not be sent. On the second Unlimited stage, course
key 3B, profile 187 at distance 1000 was still active at 1200. The
original code discarded profile 125 at 1DC2E. That left the horizon
at 864 through the next fork and into the following stages. The car
pose at 9E4E follows the difference between samples 3D0 and 3E0 of
the active road buffer. In the reproduced failure this stayed at 26
instead of the normal 18.

HeightRequest retains only a blocked profile 125 in live Unlimited,
allowing the width logic at B8BC to continue. At 333 km/h the retry
succeeded at distance 1206 and the road was level at 1289. If a raised
horizon is still active at a split, LevelSplit requests profile 125
and sets the sub CPU's profile state to 1. The original interpolator
at 1EB6 and 219E returns the horizon to 576 over the fork. The car
and road use the same height data throughout. Classic retains the
original handling of height requests.

The [grade test](GRADE_TESTS.json) holds 333 km/h and clears traffic
from the lane. It follows all 14 forks, driving the full stages with
scripted horizon changes and skipping the middle of other stages.
It also forces a rise on stage 4 to exercise fork recovery. Every
new stage must start with horizon 576 and sample difference 18.

## Radio restart in long races

B420 arms a video-frame deadline for the original B732 selection. IRQ4
increments 60B1C. 6073A stores the deadline, 6073C the period and 6073E
the replay command. At 7980, after the sprite wait, RaceRadio checks
state 12 and uses the native 56D4 producer only if the FIFO is empty.
Signed modular subtraction handles wrap because each period is less
than half the counter range. The first deadline allows eight frames
for the two preceding commands. The next deadline uses the actual
enqueue frame. IRQ2 and sample data are unchanged.

On first play the original commands 81, 82 and 85 set Z80 F808 bit 0.
The GO cue 95 clears it at 0881. Reusing the initial commands in a
race left this bit set. At 7542 it diverts engine updates to 7663.
Once the pitch input shifted right by five reaches 250, 7682 can
return without refreshing an active engine channel. This is a pitch
threshold, so the road speed at which it happens depends on gearing.

The variation assigns three unused RET entries at 0C11-0C16 to A6,
A7 and A8. The routines in 004B-005C follow the main loop jump and
end before the NMI vector at 0066. Each calls the original music reset
at 0561 and jumps to 078C, 07A1 or 07C3, skipping only the starting
engine flag. No extra GO sound is queued. The left, center and right
radio positions use A8, A6 and A7 respectively. The original startup
sequence and all music data are unchanged.

The sound link has no song-end notification. In a stock-clock trace
the final repeated sections began at different times on different
channels. The last observed terminal jumps via the Z80 8A dispatch
were 20,641, 19,258 and 20,203 video frames after the left, center
and right start commands. A short Classic case seeds two deadlines.
The extended runs hold the race countdown in Unlimited and let each
song play at its normal rate. They check the actual terminal jump,
the new start command and all 13 initial channel cursors against the
first play. The runs accelerate to 333 km/h before the restart.
They check that F808 bit 0 stays clear during live play and that
channel zero pitch follows the release of the gas pedal.
Verify audible transitions on the target cabinet. Other
clocks and sustained queue contention can shift the restart slightly.

## Record colors above ten minutes

D112 prepares the digit tiles in scratch RAM. CF0E reveals them behind
the small cars, copying only the low byte and selecting a palette at
CFCC. Depending on the animation phase, the car and trail occupy ten
or twelve bytes. The first digit at 110468 can therefore be revealed
at position 31 or 32. The old limit of 31 gave it route colors (8B31)
in the latter case. The comparison at CFD2 now includes 32 in the time
palette (8431). The build verifies the single immediate byte at CFD5.
The stored times and locations of neighboring columns are unchanged.

The score and badge fixtures inspect the visible cells after the reveal.
They cover row one at 10:52.90, rows two and three at 9:59.98 and
10:00.00, and rows four through seven at 15:19.59. These checks cover
the live palette as well as the scratch digits.

## Ranking exit and steering

After initials, the original B700 transition could blank partway through
a frame. B20E could reveal the new grid while traffic and road data were
still being initialized. The exit waits for 7DDA, clears display bit 5 of
60B6F and writes the shadow to 140005, the port also written by 7CA0.
The countdown at 60608 keeps the display off through eight attract ticks.
Credits are still polled. Menu entry gives the road generator five ticks
to leave the screen before revealing the blue page. Verify the two extra
port writes and raster timing on a board.

The two road profile samples read at BF6E sometimes differ slightly even
on straight roads. The arithmetic shift at BF92 rounded -7 to -1 and
+7 to zero. At speed the former caused a two-unit pull to the right.
BendForce at 3F150 treats -63 through -1 as zero only on live straight
roads (60B12 equals 1, state 12) in both modes. Larger changes and bend
entries still reach the original shift. The centered-wheel test uses the
real road generator and clears collisions. It resets the driving line
each frame and samples lateral contributions before road width adjustment.
It observed 164 small negative samples in Unlimited and 182 in Classic,
including stretches at positions 279-349, 683-789 and 1064-1119.

With both wheels on pavement, live Unlimited uses Classic steering
through 293 km/h. Above that, CornerSpeed at 3F11E limits the speed
operand at C244 to 293 for the tight-turn penalty. BendForce computes
the Classic outward step at 293, preserving integer truncation before
doubling. C280 supplies the filtered steering step to ApplySteering.
For both components, multiply the signed step by (speed - 293), add
the saved remainder, divide by 293 at 3F1FA and add the quotient
to the base step. The previous build divided the extra outward force
by 2344, which made it too easy to hold a turn as speed rose.
PerDistance at 3F1D6 carries the signed remainders separately in 6060A
(steering) and 607C4 (outward force). Each clears on its zero or stock
path. Neither calculation changes the speed register or road progress.

The steering test compares D0 on entry and at the position write.
The paired grip test supplies controlled profile samples, steering and
speeds. After eight settling updates it totals both displacements over
12 or 96 updates on radii 45, 61, 121 and 316 in both directions.
It checks 16 full-speed pairs plus 12 samples at the threshold and
intermediate speeds. The test reads both signed remainders before and
after each window and requires exact agreement with the two products.
That includes fractional motion left from the previous steering direction.
This tests the response per distance under steady inputs. At full speed
there is still about 12% less time to react in Unlimited.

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
At 9AB8, FinishSeconds converts three BCD digits and the saved fraction
to 0 through 9999 binary tenths in 60BDA, bypassing 9AF6. The enlarged
bonus panel starts at 110642. The game clears both halves of the hundreds
digit when the balance drops below 100 seconds. Only positive tenths pay.

The end animation can switch to the map while a long tally is running.
In the first 999.9-second trial, batching only above 99.9 seconds left
37 tenths unpaid. At 600 tenths or above, PaySeconds now posts 10,000,000
points through 9A90 and subtracts 99 before 9A34 removes the last tenth
of the batch. Smaller balances use 9A8A. At most 94 batches and 599
single awards precede the zero frame. The score caps at
999,999,999. The [countdown checks](COUNTDOWN_TESTS.json) match
each posted amount to its addition, including saturation.

## Music screen sky

The radio background loader at E150 expands the map at 383F2 into
40 columns and 28 rows starting at 10F030. In Rev B the first cell of
row 14 uses wheel tile 0C81 in the sky. The variation selects 0C80
at 38544 to match the following three cells. Row 16 keeps 0C81 at
385B6. Against the preceding build only byte 38545 and the two bytes
of the service check at F84 changed. Code and graphic chips are unchanged.

The short radio test and the three full radio selections check page F
and compare all 64 sky pixels at x0 through x7, y112 through y119 with
the adjacent sky. The same tests require the wheel rim to remain visible
16 pixels below.

## Countdown, demo steering and grid signs

Both modes use 60860 as a three-digit packed BCD word. StartSeconds clears
the high byte on entry. At 8FF6 the gate award carries into the hundreds,
caps at 999 and commits a single word for IRQ4. B74E borrows across 100
without changing the phase or the time spent at zero. At 631E the
throttle check now considers all digits. Menus retain their short timers.

The TIME heading moved one tile left to 1100B2 and 110132. Digits
occupy x48 through x71 with one blank cell on each side. SCORE still
begins at x80. The IRQ4 routine caches the last rendered value in
607C6, a free word following BendFraction, invalidated on race setup.
Redrawing unchanged tiles every frame added a missed sound service slot
late in the Classic timing tour. Caching restored the nine-slot result.
The [countdown cases](COUNTDOWN_TESTS.json) post two simulated gates
and check both rows with a nine-digit score. They exercise 99 to 164,
998 to 999, 100 to 99 with live throttle, 10 to 9, zero and timeout.

During frames 629 through 716 of the first attract drive the wheel
alternates between -62 and -69. The original display switches between
F240 at x -1 and F25E at x +3. At 9E80 the demo now holds the previous
angle inside the bands 16 through 19 and 28 through 31. The previous
angle comes from the Ferrari object's grade and angle index at offset
3A. Grade and steering direction still update normally. Player control
retains the original thresholds of 18 and 30. The attract tests require
all 44 steering changes and one stable Ferrari pose in that interval.

The playable grid loader at 3B56 reads 68 fixed records from 2B70.
Three palm pairs at 2BB0, 2BF0 and 2C30 now select Free Play sprite 06
at depths 12, 36 and 89. Both sides use palette 6C without a horizontal
flip. The lateral offsets are -336 and +336. The count, handler 4048,
starting lights and separate scenery list at 2FB0 are unchanged. The
build checks every substituted record. The HUD scenarios check the six
objects before launch in both modes.

## MAME 0.256 results

Both archives passed attract, credit, Start, radio, driving, reset-vector
and display checks. The variation waits for a new Start press after mode
selection. The local suite covers 36 gameplay cases and six timing runs.
The [extended cases](EXTENDED_TESTS.json) compare complete fork bends
and long-play radio behavior. One grade case and two curve comparisons
plus eight [traffic cases](TRAFFIC_TESTS.json), five handling cases
and two billboard cases bring the subtotal to 68. Four countdown and
finish cases and one bookkeeping case bring the total to 73.

| Case | Observation and limits |
| --- | --- |
| Live HUD, both modes | Checked SCORE, carry into nine digits, 999,999,999, the clear cell and RACE for 416 frames per mode. Sampled all 45 mark pixels for all 16 seeded counts in Unlimited. Checked Classic route tiles, two live gates and the final Unlimited count in separate scenarios. |
| Scenery | Compared all decoded foreground and background rows in seven pages per stage with the active tile RAM. Observed both page selectors in all 14 forks from each side, plus four Classic forks. Also reviewed screenshots after each Unlimited transition with the split scrolling normally and the middle of each leg skipped. |
| Mode menu | Compared 100 consecutive frames to a reference before steering. Verified the 293 and 333 speed labels, counted five and fifteen bright stops, switched the arrows and confirmed entry to the radio. |
| Menu sound, both choices | Inserted a coin with the brake flag set and active PCM voices, including a run with 8A and 96 added to the sound queue. Checked one 84 and 14 channel 7 key-ons per coin, the credit count, no stray PCM voices on visible menu frames, both surf channels after startup, one A4 through radio, and restored engine volume and active PCM during driving. These checks read registers with host audio disabled. |
| Attract, two runs | Seeded distinct leading scores. Observed Classic, Unlimited, title, Classic and Unlimited. Checked the heading and eight- and nine-digit scores. Inserted a coin on each type of page in separate runs, chose the opposite mode and compared both full tables. |
| Title | The attract test checks nine colored text cells during the title and their removal on return to driving. Inspected the oval placement in MAME. |
| Course, four runs | Checked the Classic car and original map dispatcher. Unlimited stopped at stage 9 with 56% of the course covered and stage 6 with 39% during a fork. The final-stage fixture reached the trophy at 100% after 210 ticks. Checked car coordinates, poses, trail cells, unconnected space and entry to ranking. |
| Initials, three runs | Seeded a qualifying score, entered three initials with the pedal, checked the stored letters and sampled the rendered transition in both modes. A coin during the blank interval led to the static menu. |
| Steering, two runs | Compared Classic and Unlimited at four speed settings with both steering directions. Checked each signed change and the total over 16 samples. Two additional seeded radius-45 bends checked steering at top speed without braking. Dirt and centered input retained stock displacement. |
| Credit counter | Real coin inputs gave COWREDIT 0, COWREDIT 1 and COWREDITS 2. Starting consumed one credit. All 11 cells cleared before HUD reuse. |
| Classic | The alternating-turn path loaded slots 0, 9, 17, 26, 34 and entered ending C. Peak speed was 293. |
| Unlimited, two runs | Opposite steering choices at every split reached the same 15 slots and entered ending index 0. Checked the physical half and preview at splits and both CPU path pointers during the tour. Peak speed was 333. |
| Stage marks | Inserted a partial score, then seeded all counts from 0 to 15. Checked all three pixels of every mark, including seven simultaneous four-stroke badges. Verified both headings in attract, a completed Unlimited record and the Classic route bytes. |
| Fork speed, two runs | Checked both arms in both modes. At 278 km/h and radius 61, the road increment at 26006C matched the signed integer calculation including the extra quarter on positive gains. The inside line advanced farther on both bends. Also checked a negative X sample on an ordinary curve. |
| Finish, three runs | Seeded the last road, frame totals, previous gate and countdown. Traced each bonus award through the actual packed-decimal score addition, separately from driving points. Classic paid 399 tenths and saved 3:31.80. Unlimited paid 391 and saved 10:52.90. These matched the frozen RACE clocks. The zero case paid nothing. FINAL LAP lasted 1,042, 1,026 and 244 frames respectively. |
| Stage clock, two runs | Seeded positions before the forks, held speed and lane, and let both CPUs run through the checkpoint objects. Compared both HUD clocks between gates against MAME's screen period. Verified frozen banners at 6 and 68 frames after the second gate. Classic showed 1:12.33 and 0:15.88, including a live rollover from 0:59.99 to 1:00.01. Unlimited showed 0:14.08 and 0:15.98 on successive entries in row 1. |
| Scores | Inserted eight- and nine-digit scores through game state 19, verified a 39,210-tick record displayed as 10:52.90 and compared every byte of both 20-entry arrays across swaps. The test seeds game states and scores. |
| Traffic | At fixed depth 64, speed 200, the observed depth increments were 190,464 at 293 and 272,384 at 333. This is a 43% increase for that encounter. The test holds an actor at the same depth. |
| Grass exit, both modes | Held the road position and moved the car across the actual wheel thresholds. Tested low and high gear, one wheel out with a pending shift, coasting and braking. Over 40 frames on grass Classic fell from 289 to 249 and Unlimited from 333 to 272. On pavement they gained 10 and 13 respectively over 30 frames at full throttle with no further drop. |
| Handling, three runs | Compared the source-built original with Classic and Unlimited. With the high-low-high launch sequence, measured speed at frame offset 140 was 70, 52 and 47 respectively. A seeded re-engagement advanced the ratio index to 16 instead of holding 12. On dirt with repeated shifts, speed after 30 frames was 294 originally, 261 in Classic and 245 in Unlimited. At 100 frames Unlimited had fallen from 291 to 139. |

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
cabinet output safety at the original clocks. Hardware clearance remains open.

## Local MAME installation

The previous music backdrop build passed the MAME smoke check as a ZIP. All 163 entries
matched the tested package. The installed `outrun.zip` passed the CRC check
and matched the smoke-tested ZIP byte for byte. Its SHA-256 is
`7f844a57ad549bbb8b9562e991ef533b91155af5995764e2c671d47c1103e0f7`.
