# Rev B gameplay traces

These are initial traces of the source-built programs. Addresses are hex.
Use tools/anchors.tsv and the two imported programs in OutRun.gpr for the
local annotations. Much of the original source remains data declarations.

## Frame and controls

Reset configures the mapper and returns through 7B60. 7BD4 waits for the
frame and calls enabled 64-byte object handlers. B168 indexes state at 6080C
and B17C continues to B85A, which calls the road dispatcher 868E. IRQ2 at
7C6C updates the ADC ring. 74E4 and 757E turn steering and gas into shared
inputs. 260076/77 carry successive switch samples. B768 needs an edge.
State 6 at B342 sets up the radio and falls straight into the state 7 tick.
An added menu must consume its own edge before handing off to that tick.

## Powertrain and traffic

6288 calls 6524 to smooth the pedals. 6590 scales the gas using 60B1A for
wheel contact. 660A saves old gear, then reads bit 4 of 260074. The grid
and engine restart converge at 66D4. The normal ratio transition at 6948
is suspended for four shift ticks. 6752 decays the old 260790 rev change,
and 666A can continue that delta via 260798. Repeated shifts can therefore
freeze the short launch gearing or retain acceleration on dirt.

637A uses the ratio index at 260786 to fetch a torque value at 6C4E.
67FC combines brake and rev delta. 6838 converts revs to motion and 6936
applies the E2E4 ceiling. Rev B's ceiling is 294 in 16.16 units. With the
stock pedal conversion and final ratio the scripted maximum is 293.
646A writes real speed to 260068. 6AF4 multiplies it by the road scale and
accumulates 260006. BE4E indexes the score table at BF3E by speed divided
by 16. Its last valid word is index 20, which covers 320 through 335.

The eight traffic records start at 61800 + 64 times the word at F20A.
4DAA handles a car. 50BC moves its speed toward its target. 4F0C adds
(player speed minus car speed) times integer depth times 32 to the 16.16
depth at offset 24. Near depth 200 hex it enters pass handling. 50DE handles
collision. The calculation reads the driving speed directly.

## Forks, checkpoints and display

When road position exceeds 079C, 8718 checks if the map row is already
four. Ordinary splits branch by the sign of 260050 at 8848. 260312 selects
the physical half. 260038 is the asset slot and 60BEA encodes route history.
Renderers 8D52, 943A, A95E, DC02 and DD94 can preview the slot plus eight.
89C2 advances the row and asset slot, and 8C80 dereferences the shared
course table at 260010 and the main pointer table at E528.

Sub 11D0 compares the current row with its cache at shared offset 04. Only
a mismatch reloads the path via sub table 1224 into shared offset 4F0.
DB40, DB8E and DC3E use row parity to select tile pages. 7F2A indexes five
row tick counters followed by five four-byte lap times. 4812 signals a
checkpoint through 60B62. 8FAC uses the asset slot and DIP time adjustment
for the BCD award, then updates traffic, previous lap and stage number.

## Scores and text

D17A initializes 20 records of 14 bytes at 6046E. D318 ranks the BCD
score, D2C0 inserts a row and D57E sums the row time counters on completion.
D00C renders the heading and columns. The native conversion at 806C uses
one minutes digit. These records are reset at boot. Operator statistics
at 67800 are a separate facility.

6CDE blits a five-position credit count before C526 writes the label.
6D20 clears eleven cells at 110D34, also used by the gameplay display.
6D2C is the separate free-play branch. The service menu's coin and credit
strings are independent.

## Integrity

180D2 checks eight physical lanes using the descriptors at 18420 and
the routine at 18450. For each pair of bytes in one lane, XOR the first
into the low byte and the second into the high byte. Shift right once.
If the old low bit was set, XOR 8810. Start at zero. Compare the results
in reverse descriptor order at 0F80-0F8F. The first main pair starts at
CPU address 1000, excluding that table. All other lanes cover whole chips.
No checks or failure paths are disabled. The 8272 operator RAM check is
independent.

Cross-checks included the [CannonBall engine analysis](https://github.com/djyt/cannonball/tree/master/src/main/engine)
for likely routine entry points. The addresses and behavior above were
checked against this project's own assembled Rev B disassembly.

