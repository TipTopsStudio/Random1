# Remaining development

1. Run differential tests against an authorized, isolated T6 runner. Record exact scheduling, types and common builtin behavior before changing the current baseline.
2. Expand the ARC-language parser against representative authorized source. Acceptance requires successful parse and bytecode execution tests for structs, localized strings and remaining Bot Warfare syntax.
3. Resolve the Bot Warfare dependency graph. Acceptance requires both actual mod files and required authorized dependencies to link and run, with native methods backed by scene systems and covered by tests.
4. Add game host interfaces for player state, navigation, input, simulation, collision and match callbacks. Accept each with working scripted local multiplayer tests before introducing server-authoritative networking.
5. Decode compiled T6 PC objects with validated headers, bounds-checked tables, string resolution and opcode tests. Accept with source/object differential fixtures.
6. Add original Zombies-compatible host systems and sample maps after multiplayer gating tests pass. Accept with an actual compatible script exercising rounds, purchases and revival.
7. Extend debugger and portability. Accept with source breakpoints, step operations, local/global/entity inspection and release smoke tests for every shipped target.
