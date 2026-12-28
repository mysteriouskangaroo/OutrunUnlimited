---
name: arcade-project-setup
description: Start an arcade ROM extension, port an existing arcade project workflow to another game, or add source-built original and variation trees with functional, input lag, frame budget and sound regression tests. Use for arcade board and emulator projects.
---

# Set up an arcade project

Read the bundled `references/ARCADE_WORKFLOW.md` before implementation. In
a source checkout use `../../docs/ARCADE_WORKFLOW.md` instead. Read the
target project's existing instructions and inspect its files first.

1. Identify the target, board revision and authorized local inputs. Reuse
   confirmed details. If the original set is uncertain, leave it untouched
   and do independent setup while resolving its identity.
2. From this skill directory run
   `python scripts/setup.py PROJECT_DIRECTORY VARIATION_SLUG` for a new tree.
   For an existing project merge the workflow into its own rules and
   commands. Preserve existing files and local user work. Replace starter
   instructions with the game's real commands, tools and hardware limits.
3. Implement the source build, structural checks, isolated local package
   and smoke test. Trace and annotate the original program. Keep builds
   reproducible without downloading ROMs. Separate local tests from CI.
4. Implement executable functional and timing tests following sections 4
   and 5 of the workflow. Measure a baseline on the source-built original.
   Include each processor, real input responses, high-load paths and
   interprocessor communication. Prove the checker fails on a bad sample.
   Use this board's deadlines and observed cadence. Never reuse another
   game's addresses, clocks, thresholds, samples or hardware clearance.
5. Fork the verified original into the named variation, record its identity,
   and add matching and extension-specific scenarios. Make the normal
   local verification command run both suites and propagate failures.
   Rebuild, test, and report measured margins, symptoms and remaining gaps.
   If inputs or tooling are unavailable, state which checks are pending.
   Creating the scaffold alone does not verify the game.

