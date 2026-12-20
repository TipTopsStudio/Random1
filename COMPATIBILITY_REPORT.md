# T6 compatibility report

| Library | Discovered | Compiled | Linked | Executed |
| --- | --- | --- | --- | --- |
| Original demo fixtures | 2 | 2 | 2 | 2 exercised by the Godot and Windows demo runs |
| Bot Arena and Training Range library | 2 | 2 | 2 | Both exercised by the Training Range integration test |
| T6 Bot Warfare checkout | 2 | 2 | 0 | 0 |
| Bot Warfare plus local dependency sources | 29 | 24 | 0 | 0 |

Both upstream Bot Warfare files compile after adding `foreach` and script method calls inside expressions. Linking still reports three missing includes, missing qualified game functions, and unresolved host calls for player state, movement overrides, navigation and other engine features. The dependency inventory captures statically visible references and field names. Dynamic call targets and effects require a linkable library and a host API. Bot Arena and Training Range use project-authored GSC.

The runtime has tests for 24 built-ins. The same two standalone Bot Warfare scripts now produce 171 link diagnostics, down from 397. The combined local scan compiled 24 of 29 files, up from 19 before conditional expressions and release developer blocks. The combined scan still reports five compile failures and unresolved imports, script calls, and engine functions. The database inventories 125 compiled T6 object opcode identifiers as unimplemented. The addon recognizes the PC object header to identify compiled input.

- [Machine-readable compatibility database](documentation/compatibility.json)
- [Bot Warfare lexical dependency inventory](documentation/bot_warfare_dependencies.json)
- [Test results and benchmark](TEST_RESULTS.md)
- [T6 compiler limitations](https://plutonium.pw/docs/modding/gsc/compiler-limitations/)
- [T6 Bot Warfare source](https://github.com/ineedbots/t6_bot_warfare/tree/cafee7d585160b046dc928f90798a611683e6cd1)
