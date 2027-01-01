# OutRun timing checks

Run `python tools/test_game.py` after both local builds. It runs timing
first, then the 36 gameplay cases. Use `python tools/test_performance.py`
to repeat just the six timing cases. A failed check exits nonzero. Inspect
`src/outrun-unlimited/build/performance.json` and the per-case logs in
`src/<tree>/build/perf-<mode>-<scenario>/log.txt`. The runner invalidates
the previous result on entry. [Reviewed observations](PERFORMANCE.json)
stay separate from the working report.

`python tools/test_performance_checks.py` uses recorded metrics and bad
samples in source-only CI. That job exercises the checker without MAME.
Only local emulation measures a candidate.

## Results for the reviewed build

WolfMAME 0.256W ran with isolated settings and the verified source-built
packages. The probe clock is emulated time. Host video and sound output
were disabled. All six cases met the two-frame **33.303 ms** update budget.
The tightest measured margin was **1.581 ms** on the Unlimited main CPU.
Neither CPU recorded a late update. Every measured road and sprite exchange
kept its normal two-frame cadence.

| Run | Video frames | Main peak ms | Sub peak ms | Skipped sound slots | Longest FIFO wait ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original drive | 1,303 | 31.280 | 30.723 | 0 | 76.0 |
| Classic drive | 1,317 | 31.593 | 30.733 | 0 | 75.8 |
| Unlimited drive | 1,313 | 31.722 | 30.741 | 0 | 75.7 |
| Original tour | 3,652 | 28.924 | 30.681 | 9 | 189.0 |
| Classic tour | 3,556 | 29.269 | 30.655 | 9 | 117.6 |
| Unlimited tour | 11,006 | 29.110 | 30.722 | 27 | 220.2 |

Two additional drive runs seeded 100 million points at GO by setting
the leading byte at 607C8 to 1. Both exercised the nine-digit display
during traffic, a crash and recovery. The main CPU peaked at 31.572 ms
in Classic and 31.702 ms in Unlimited. Both passed the same input and
timing limits with zero missed sound slots. These isolated runs are
separate from the six standard measurements above.

### Input and load

The drive fixture starts through the actual coin and Start ports. It holds
position during the control sequence and checks for at least five active
cars for 250 frames and at least 100 sprites at peak. It then puts the car
on the shoulder at 293 km/h. The game must trigger a collision, complete
recovery and accelerate again. This is a repeatable workload with seeded
state. It does not reproduce every possible crash or trajectory.

All ten control edges in **each** mode matched the original at all three
endpoints. Each input row records the control, injection frame from GO,
frames to recognition, frames to effect, and frames to the first subsequent
sprite swap. Frame one ends at the next frame callback.

| Control | Recognition | Game effect | Next swap |
| --- | ---: | ---: | ---: |
| Gas | 3-4 | 5-6 | 6-7 |
| Steer left or right | 2-4 | 4-6 | 5-7 |
| Brake | 3-4 | 9-10 | 10-11 |
| Gear shift | 2-3 | 2-3 | 3-4 |

The effect markers are positive rev change, lateral motion in the requested
direction, negative brake delta and shift countdown respectively. The swap
marker bounds the wait for a handoff after observing the effect. Actual
pixel visibility, display processing, USB polling and cabinet response
remain unmeasured. The checker rejects any additional frame against the
corresponding original edge, even if the average stays the same.

The tour seeds speed, engine, position, crash state and time. It skips the
middle of each leg and alternates forks. The fixture samples 210 frames
per road. If a collision interrupts the full-speed samples, it keeps all
recorded work and allows up to 240 extra frames before the split.
The test pins the car to one line, so repeated hits can sustain a skid
and suppress throttle. During these extra frames only, it clears 60B18
and 60BDE along with the usual tour setup. The separate drive test
still requires unaided crash recovery. This run needed no extra frames.
Each stage needs at least ten
full-speed road updates outside a split at the speed used by the multiply
at 6AF4 or 3ED64, observed at 6AFA. All five original and Classic legs reached
293 km/h. All 15 Unlimited legs reached 333 km/h. The harness verifies the
ordered slots, both processors' work in each stage, forks and finish.
Continuous natural driving and the opposite fork sequence need separate
coverage. The functional suite also checks reversed choices.

### CPU and display limits

The board clock gives 1048000 / 62937 milliseconds per video frame. The
countdown writes at main 7CBE and sub 1090 must release exactly one task
per frame, alternating between CPUs. Main 7DF4 to 7BFC and sub 1196 to
107A measure elapsed spans including waits and interruption. The sub
endpoint precedes its trailing delay loop. The native counters at 060BA4
and 26004A catch waits that observe a countdown below -1. Main 7986
publishes sprites, 7CE8 exchanges buffers and sub 1074 flips the road.
Require timely handoffs, no duplicate publication or orphan swap, and no
gaps. One boundary sample may straddle the recording window.

The main IRQ4 interval covers 7CBE through 7D78, excluding entry and return.
Its worst observed tour value was 11.754 ms. The checks require the sampled
interrupt and publication-to-swap interval each to fit inside one frame.
For both CPU spans a peak over the reference by more than 1 ms or a mean
increase over 5% fails. The IRQ4 peak also has the 1 ms growth limit.
These are project review thresholds in addition to the deadline. Different
tour lengths and scenery make the tour comparison a coarse warning.

### Sound and remaining risks

The main CPU services the sound link in the level 2 ADC interrupt. Three
opportunities occur per video frame. Routine 564E sends a queued command
or idle byte in one of every eight slots and parameters in the rest.
The test checks FIFO writes at 060920-06093F against dequeue at 567C,
then compares every latch byte at FFFF07 with the Z80 port read.

All **66,396** transmitted bytes reached the Z80 in order. The longest
latch-to-read delay was 12.20 us. All 930 queued commands drained.
All three drives missed zero sound service slots. The longest interval
across drives was 8.528 ms. An early three-digit HUD build missed one
extra slot on the Classic tour. Drawing only changed seconds restored
the previous Classic tour count without changing the thresholds.
The Unlimited tour missed 27 opportunities, all during forks. This
matches the previous count. Its longest interval was 16.652 ms.
The reviewed ceilings remain zero drive skips for
Original and Classic, one for Unlimited, and 9, 9 and 28 tour skips
respectively. These limits predate this tuning. The test reports
each gap and rejects a full frame with no service. The longest
allowed interval is one video frame plus 50 us of scheduling tolerance.
Any wrong or lost byte, FIFO overwrite, outstanding command or delivery
over the 50 us budget fails.

The longest queue wait was 220.2 ms on the forced Unlimited tour,
down from 290.4 ms with the lighter drift. The peak queue fell from
seven to five entries. All tours stayed under the 18-frame limit.
Drives have a five-frame limit. The forced tour queued 658 commands,
down from 897. This fixture repeatedly sets the position and clears
the crash state. The separate drive test allows normal crash recovery
and peaked at 75.7 ms in Unlimited.
Repeat this section in normal play with audio enabled before attributing
any audible delay to the ROM or the host. The checks cannot establish
sound fidelity, host frame pacing, exhaustive gameplay or board safety.
