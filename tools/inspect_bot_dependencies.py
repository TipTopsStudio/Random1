"""Inventory textual GSC references without importing the source into the game."""

import argparse
import collections
import json
from pathlib import Path
import re

TOKEN = re.compile(
    r'(?P<ignore>//[^\n]*|/\*[\s\S]*?\*/)|(?P<string>"(?:\\.|[^"\\])*")'
    r'|(?P<word>[A-Za-z_]\w*)|(?P<symbol>::|\[\[|\]\]|[^\s])'
)
LANGUAGE = {"if", "while", "for", "foreach", "switch", "return", "thread", "wait"}


def inspect(path: Path) -> dict:
    text = path.read_text(encoding="utf-8-sig", errors="replace")
    tokens = [m.group() for m in TOKEN.finditer(text) if m.lastgroup not in {"ignore", "string"}]
    code = " ".join(tokens)
    selector = r"[A-Za-z_]\w*"
    file_path = rf"{selector}(?: \\ {selector})*"

    def normalized(value: str) -> str:
        return value.replace(" ", "").replace("\\", "/")

    definitions = set(re.findall(rf"\b({selector}) \( [^{{}};]*? \) \{{", code)) - LANGUAGE
    includes = sorted({normalized(name) for name in re.findall(rf"# include ({file_path}) ;", code)})
    qualified = sorted({f"{normalized(target)}::{name}" for target, name in
                        re.findall(rf"({file_path}) :: ({selector})", code)})
    calls = collections.Counter(re.findall(rf"\b({selector}) \(", code))
    return {
        "includes": includes,
        "qualified_references": qualified,
        "function_definitions": sorted(definitions),
        "external_call_candidates": sorted(calls.keys() - definitions - LANGUAGE),
        "field_names": sorted(set(re.findall(rf"\. ({selector})\b", code))),
        "function_pointer_syntax_count": tokens.count("[["),
        "status": "lexical inventory; dynamic targets and engine API classification unresolved",
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source_directory", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    scripts = {
        path.relative_to(args.source_directory).as_posix(): inspect(path)
        for path in sorted(args.source_directory.rglob("*.gsc"))
    }
    if not scripts:
        parser.error("no GSC files found")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps({"scripts": scripts}, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
