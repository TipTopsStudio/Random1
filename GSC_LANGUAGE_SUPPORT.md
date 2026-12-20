# Source language support

The implementation covers decimal signed 32-bit integer values, decimal floating-point values, quoted strings, undefined, entities, vector literals and reference arrays. Arrays start with `[]`; use integer and string indices, `.size`, assignment, or `undefined` to remove an entry. The VM supplies `self`, `level`, and `game`. Vectors support component access and a subset of arithmetic.

Supported control flow includes `if`, `else`, `while`, `for`, `foreach`, `switch`, `break`, `continue` and `return`. Standalone assignments support arithmetic and bitwise compound operators, increment and decrement. Expressions include short-circuit logical operations. Functions can call their own script, an included library or a qualified `path\\script::function`. Script method calls can appear inside expressions. Named references such as `::function` can be stored and invoked via `[[reference]]()`, including in entity-bound calls.

Threads support cooperative `wait`, event-name `waittill` with local output variables, `notify` payloads and `endon`. A newly scheduled thread is entered by the scheduler. Notifications wake waiters on a subsequent host tick. Exact T6 scheduling, conversion rules and numeric representation still require a reference comparison.

The VM snapshots the keys at entry to `foreach`, then reads each value at its iteration. Numeric keys are visited before string keys in the current implementation. Reference VM iteration order and mutation behavior still require comparison.

Scripts can construct records with `spawnstruct()`, assign and read their named fields, and store them inside arrays or other structs. Records and arrays share the collected VM heap. Conditional expressions evaluate only the selected branch. The release parser skips developer blocks delimited by `/#` and `#/`. Known gaps include animation references, localized strings, compiling developer-only blocks, script preprocessor extensions, and most native entity methods. PC compiled object imports produce a diagnostic.
