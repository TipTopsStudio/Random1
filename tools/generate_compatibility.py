"""Update the local compatibility inventory from measured artifacts."""

import argparse
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
NATIVE_DOC = "https://github.com/jcsalinas20/GSC-Studio-BO2-Documentation/blob/main/Native%20Functions.cpp"
T6_CODE = "https://github.com/xensik/gsc-tool/blob/bc3a9b827734f5cf5741eee4bce03a98427bca94/src/arc/engine/t6_code.cpp"

NATIVES = {
    "abs": (["number"], "same numeric type", "language"),
    "assert": (["condition"], "undefined or script error", "mod_support"),
    "ceil": (["number"], "rounded float", "core_natives"),
    "distance": (["vector", "vector"], "distance as float", "core_natives"),
    "distance2d": (["vector", "vector"], "distance in the T6 X/Y plane", "mod_support"),
    "distancesquared": (["vector", "vector"], "squared distance as float", "mod_support"),
    "floor": (["number"], "rounded float", "core_natives"),
    "gettime": ([], "host simulation milliseconds as integer", "core_natives"),
    "getdvar": (["name"], "stored string or empty string", "mod_support"),
    "getdvarfloat": (["name"], "stored number as a float or zero", "mod_support"),
    "getdvarint": (["name"], "stored number truncated to an integer or zero", "mod_support"),
    "isarray": (["value"], "0 or 1", "language"),
    "isdefined": (["value"], "0 or 1", "language, events"),
    "isinarray": (["array", "value"], "0 or 1", "mod_support"),
    "isstring": (["value"], "0 or 1", "mod_support"),
    "println": (["values..."], "undefined", "language"),
    "randomint": (["positive integer upper bound, exclusive"], "nonnegative integer", "core_natives"),
    "randomintrange": (["minimum, inclusive", "maximum, exclusive"], "random integer in range", "mod_support"),
    "setdvar": (["name", "string or number"], "undefined", "mod_support, Training Range settings"),
    "spawnstruct": ([], "dynamic struct", "mod_support"),
    "sqrt": (["nonnegative number"], "square root as float", "language"),
    "vectordot": (["vector", "vector"], "dot product as float", "core_natives"),
    "vectornormalize": (["vector"], "unit vector or zero", "core_natives"),
    "vectorscale": (["vector", "scalar"], "scaled vector", "mod_support"),
}

TESTED_FEATURES = {
    "integers, floats, strings, undefined and vectors": "language, core_natives",
    "integer and associative array keys": "language",
    "array aliasing and cyclic collection": "language",
    "struct fields and mixed array/struct cycles": "mod_support",
    "VM-local dvars": "mod_support, Training Range settings",
    "foreach with value and key bindings": "iteration, arena patrol recovery",
    "entity fields, self, level and game": "language, Godot integration",
    "arithmetic, bitwise and short-circuit logical operators": "language",
    "conditional expressions and release developer blocks": "mod_support",
    "if, else, while, for, break, continue and return": "language",
    "switch, fallthrough and nested control transfer": "selections",
    "functions, includes and qualified calls": "language, diagnostics, Godot integration",
    "local, qualified and entity-bound function pointers": "language",
    "script method calls in expressions": "language, arena patrol recovery",
    "thread, wait, waittill, notify and endon": "events, Godot integration",
    "entity destruction and execution limits": "events, limits, Godot integration",
}

OPEN_FEATURES = [
    "animation references", "localized strings", "T6 PC bytecode execution"
]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bot-scan", type=Path, default=ROOT / "build/bot_warfare_scan.json")
    parser.add_argument("--fixture-scan", type=Path, default=ROOT / "build/scan.json")
    parser.add_argument("--arena-scan", type=Path, default=ROOT / "build/bot_arena_scan.json")
    args = parser.parse_args()
    opcode_source = ROOT / "third_party/gsc-tool/src/arc/engine/t6_code.cpp"
    opcodes = re.findall(r"\{\s*(0x[0-9a-fA-F]+),\s*opcode::(OP_\w+)\s*\}", opcode_source.read_text(encoding="utf-8"))
    natives = {
        name: {
            "status": "Tested", "identifier": None, "parameters": params, "returns": returns,
            "references": [NATIVE_DOC], "implementation": "native/runtime.cpp",
            "test": "tests/native.cpp: " + test,
            "known_difference": {
                "gettime": "Follows Godot host ticks, without reference-engine tick quantization.",
                "randomint": "The VM uses a local Mersenne Twister stream.",
                "randomintrange": "The VM uses a local Mersenne Twister stream.",
                "getdvar": "Reads a VM-local setting.",
                "getdvarint": "Reads a VM-local setting.",
                "getdvarfloat": "Reads a VM-local setting.",
                "setdvar": "Updates VM-local settings only. Engine flags and replication are outside this implementation.",
                "println": "Uses Godot output or the host callback.",
            }.get(name),
        }
        for name, (params, returns, test) in NATIVES.items()
    }
    bot_inventory = json.loads((ROOT / "documentation/bot_warfare_dependencies.json").read_text(encoding="utf-8"))
    call_candidates = {name.lower() for entry in bot_inventory["scripts"].values()
                       for name in entry["external_call_candidates"]}
    report = {
        "profile": "T6 PC source subset",
        "windows_display": "SunsetMonitor GDextension host methods rates, apply_rate and restore_rate for exclusive fullscreen, plus video_headroom for the replay buffer. No GSC API changes.",
        "behavior_verified_against_reference_vm": False,
        "fixtures": json.loads(args.fixture_scan.read_text(encoding="utf-8")),
        "bot_arena": json.loads(args.arena_scan.read_text(encoding="utf-8")),
        "bot_warfare": json.loads(args.bot_scan.read_text(encoding="utf-8")),
        "natives": natives,
        "bot_external_call_candidates": sorted(call_candidates - natives.keys()),
        "candidate_status": "Unclassified lexical references; actual native calls require linkable source.",
        "language": {**{name: {"status": "Tested", "test": test} for name, test in TESTED_FEATURES.items()},
                     **{name: {"status": "Unimplemented"} for name in OPEN_FEATURES}},
        "t6_object_opcodes": {byte: {"name": name, "status": "Unimplemented", "reference": T6_CODE}
                              for byte, name in opcodes},
    }
    path = ROOT / "documentation/compatibility.json"
    path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"{len(natives)} tested natives; {len(opcodes)} indexed T6 object opcode identifiers")


if __name__ == "__main__":
    main()
