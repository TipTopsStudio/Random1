# MWR

[![Watch the trailer](https://tiptopsstudio.github.io/Random1/watch.jpg)](https://tiptopsstudio.github.io/Random1/)

**[Watch the trailer](https://tiptopsstudio.github.io/Random1/)** · **[Download the game](https://github.com/TipTopsStudio/Random1/releases/latest)**

Trailer music: "Furious Freak" Kevin MacLeod ([incompetech.com](https://incompetech.com)), licensed under [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/).

# Cod Mash Up · T6 Runtime

Run the project or open the Windows export to play **Training Range**. Defeat two bots on a compact first-person map with a central wall and two side cover blocks. Recruit is the default. Use **WASD** to move, the mouse to aim and fire, **R** to reload, and **Esc** to pause and choose a difficulty. [Training Range guide](documentation/TRAINING_RANGE.md)

The overhead [Bot Arena](documentation/BOT_ARENA.md) remains available at `examples/bot_arena.tscn`. The score and threading demo is `examples/runtime_demo.tscn`. To inspect bot behavior in the **T6 Runtime** dock, set the source root to `res://gsc/arena` and choose **Scan directory**.

## Godot API

```gdscript
var gsc = ClassDB.instantiate("T6Runtime")
gsc.load_directory("res://gsc/custom")
gsc.compile_all()
gsc.link_all()
var thread_id = gsc.execute("main", "main")
gsc.tick(0.016)
print(gsc.report())
```

Call `tick(delta_seconds, budget = 10000)` from the owner node's process loop. `execute(script, function, arguments = [], entity_id = 1)` returns a positive thread ID when scheduled, or zero on failure. Read completion values from `report().outcomes`. The last 2,048 outcomes are retained. `load_directory` resets the VM and discovers source recursively. `add_source(path, source)` can add an in-memory script. `initialize("t6")` resets the VM explicitly.

Register nodes with `addons/t6_runtime/entity_host.gd`. Use `get_field(id, name)`, `set_field(id, name, value)`, `notify_entity(id, name, payload = [])`, and `inspect_threads()` at runtime. Entity IDs 1 and 2 are `level` and `game`. Set limits through `set_limits(options)` after loading the library.

## Windows tools

| Tool | Purpose |
| --- | --- |
| setup.bat | Resolve the pinned godot-cpp checkout and local SCons package |
| build_debug.bat | Build the editor/debug extension |
| build_release.bat | Build the release extension |
| run_tests.bat | Run native and Godot tests |
| scan_gsc.bat | Scan source and write JSON and Markdown under build |
| launch_demo.bat | Open Training Range |
| tools/export_test.ps1 | Export and run a headless smoke test on the Windows release |

For a second project, copy `addons/t6_runtime`, enable the plugin, and add your shippable GSC directories to the export preset's non-resource include filter. Keep the extension resource in the export and distribute the included godot-cpp license with the DLL. The addon builds with the local Windows x64 MinGW toolchain and targets the Godot 4.3 API. The demo and export were verified on Godot 4.8.

Use `tools/scan.ps1 -Directory <mod-root> -AdditionalDirectory <dependency-root>` to scan libraries together without copying their contents. From GDScript, `load_directory` starts a new library and `append_directory` adds a root. Duplicate normalized script paths produce diagnostics. Use `set_dvar` and `get_dvar` to exchange VM-local settings.

See [implementation status](IMPLEMENTATION_STATUS.md), [language support](GSC_LANGUAGE_SUPPORT.md), [known issues](KNOWN_ISSUES.md), and [test results](TEST_RESULTS.md).
