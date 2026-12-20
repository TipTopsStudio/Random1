# Third-party dependencies and references

- godot-cpp `godot-4.3-stable`, commit `fbbf9ec4efd8f1055d00edb8d926eef8ba4c2cce`, MIT. Keep `third_party/godot-cpp/LICENSE.md` with binary redistributions. [godot-cpp](https://github.com/godotengine/godot-cpp/tree/godot-4.3-stable)
- SCons 4.10.1, MIT, installed into the ignored build directory for build orchestration. [SCons](https://pypi.org/project/SCons/4.10.1/)
- xensik/gsc-tool, GPLv3. The local source checkout was studied at `bc3a9b827734f5cf5741eee4bce03a98427bca94`. Release 1.6.2 acted as a separate compiler for the original fixtures. Its code is outside the addon and the runtime links only godot-cpp. [gsc-tool](https://github.com/xensik/gsc-tool)
- Experiment5X/GscInterpreter, inspected at `0220fdfb7efe5776d83a542e13a00899e2fec0d7`. Its Haskell evaluator targets different GSC dialects. No interpreter code is incorporated. [GscInterpreter](https://github.com/Experiment5X/GscInterpreter)
- T6 Bot Warfare, inspected locally at `cafee7d585160b046dc928f90798a611683e6cd1`. The examined revision contained no license file. Only the dependency inventory and scan evidence belong to the project deliverables. [T6 Bot Warfare](https://github.com/ineedbots/t6_bot_warfare)
- T6 Modding Resources was examined as a reference index. Game-derived assets and scripts are outside the addon and demonstration. [T6 Modding Resources](https://github.com/Yallamaztar/T6-Modding-Resources)

The release export includes a copy of the godot-cpp MIT license alongside the executable.
