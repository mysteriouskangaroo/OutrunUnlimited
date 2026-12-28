# Reusable workflow for an arcade game extension

Copy this document into a new project. Start a short AGENTS.md with the
target board, input policy, commands and release restrictions for that game.
Keep past experiments and address-level notes outside the reusable instructions.

## 1. Identify the board and inputs

Record the game revision, parent or clone, driver version, chip labels,
socket sizes, populated ranges, lane order, processor types, clocks and RAM.
Check the board manual or schematic, the matching emulator driver and actual
program access. A driver's reserved region can be larger than installed ROM.
Distinguish physical bytes from any CPU execution view.

Confirm which local set is the user's unmodified input. Preserve it in an
ignored input directory, separate from a mutable emulator installation. Never
download game ROMs. Keep tools, intermediate builds, full archives and
analysis databases out of version control. Pin tool versions and references.

## 2. Establish a working original

- Bootstrap from the supplied program chips once. Interleave by socket and
  address. Preserve untranslated bytes as explicit data in assembly.
- Build the physical program from source alone. Require full coverage,
  resolved symbols, fixed entry points, exact chip capacities and a
  reversible lane split. Record a machine-readable structural report.
- Import the assembled images into the analysis tool. Start at reset,
  interrupts and dispatchers. Save discovered names, readers, side effects
  and comments reproducibly. Carry them back into source.
- Trace diagnostics and delayed integrity checks before editing covered
  ranges. Preserve all checks and their failure behavior. If expected values
  change, regenerate by the native rules and verify the final assembly.
- Package locally with the immutable template. Verify every member. Boot the
  exact package in an isolated emulator at the original clocks. Exercise
  attract, coin, controls, game start and an actual gameplay transition.
  Record observed behavior and any unresolved issues.

## 3. Fork a verified variation

Keep the original tree independent. Copy its source and analysis into a named
variation. Bind the fork to the original build report. For each change write
down the triggering input, caller, authoritative state, downstream readers,
display and physical effects. Follow the other CPUs as well. A logical
counter may double as a buffer selector or fixed table index.

Budget code, data, stack, RAM lifetime, sprites, interrupt time, watchdog
service and bus contention before allocating space. Inspect computed readers
and cold boot, idle, play, recovery, transitions, multiplayer and service
paths. An empty-looking range needs ownership evidence. Document remaining
risks. Never expand the board silently.

## 4. Test the actual extension

1. Reproduce each bug on the source-built original. Keep a normal-play
   control case as well as the failing input sequence.
2. Test boundaries, both directions of a branch, repeated states, wraparound,
   deaths, long sessions, returning to attract and re-entry with previous data.
   Check what is drawn, heard and written as well as internal counters.
3. Distinguish real-input tests from state-seeded tests. State seeding can
   isolate a rare path. It cannot demonstrate an uninterrupted playthrough.
   Keep probes, debug keys and emulator-only helpers out of the shipped game.
4. Rebuild after changes, invalidate stale evidence, and bind test reports to
   the package tested. Treat script errors and unexpected resets as failures.
   Keep CI source-only. Run local package and emulator checks separately.
5. Measure worst-case frame and interrupt duration at stock clocks. Include
   busy scenes and transitions. Look for dropped inputs, clipped sprites,
   missed handshakes, resets and audio or motor issues.

## 5. Establish and enforce timing budgets

Build the timing harness with the original, before editing behavior. Keep
this step in the project's AGENTS.md and normal local verification command.

1. Trace reset, frame interrupt, game update, rendering, input sampling and
   sound service on each processor. Find the actual release and completion
   events, flag ownership, buffer exchanges, watchdog and overrun counters.
   Record the evidence in the hardware map and source. Derive each deadline
   from board clocks, scan timing and the program's native cadence. Some
   tasks legitimately alternate frames or run at different rates.
2. Use passive emulator probes and emulated timestamps at stock clocks.
   Log update and interrupt intervals, worst frame and scene, time left
   before the deadline, late flags, missed releases, stale buffers, queues
   and handoffs. State the precise endpoints and any excluded work.
   Keep host throughput, display latency and audio playback separate.
3. Replay matched input edges at different phases. Measure frames to game
   recognition, effect and the next display handoff. Require every sample
   to arrive. Include idle, peak object load, effects, collisions, recovery,
   level boundaries and the busiest new paths in every mode. Check the
   actual load, speed and state reached, not just the setup writes.
4. Where applicable trace producer, queue, latch and receiver. Distinguish
   delayed service from dropped or reordered data. Record original quirks,
   new outliers and explicit limits. Compare equal workloads directly.
   Use per-scene or per-event budgets for longer or different paths.
5. Make missing coverage, probe errors, timeout, resets, missed deadlines,
   broken synchronization, dropped data and added response frames fail
   the command. Guard headroom before a visible stall occurs. Demonstrate
   failure with a known bad observation. Never raise a limit automatically
   on a new build. Investigate and document any accepted exception.
6. Run functional and timing checks after ROM changes. Save machine-readable
   results for both the reference and candidate with source, package,
   emulator, probe and stimulus identities. Invalidate the old result
   before starting. Keep a reviewed reference separate from fresh output.
   CI may test the checker with synthetic or recorded metrics without ROMs.
   Only local runs on the exact packages count as emulator verification.
   Schedule real display, audio, input and board checks separately.

## 6. Deliver with explicit evidence

Report the changed chips, exact build and test commands, measured outcomes
and open risks. Distinguish assembled, emulator-tested, interactively tested
and approved for hardware. Preserve the first installed archive before an
authorized deployment. Verify the installed set and roll back on failure.
Check board revision, actual device pinouts, capacity, readback and output
safety before installation.

## Suggested files

| File | Purpose |
| --- | --- |
| AGENTS.md | Active project rules and commands |
| project.json | Driver, tools, physical chip map and local paths |
| src/originals/asm and ghidra | Canonical source and reproducible analysis |
| src/originals/HARDWARE_MAP.md | Physical resources and evidence |
| src/originals/GAME_RULE_TRACES.md | Cross-function behavior and limits |
| src/variation/BASELINE.json | Identity of the verified original |
| src/variation/asm and ghidra | Changes specific to the extension |
| tools and tests | Assembly, verification, probes and regressions |
| docs | Decisions, test reports, unresolved risks and references |

The reusable part is the sequence of evidence and checks. Derive the
assembler, memory map, integrity calculations, timing budget and deployment
rules from each new board.
