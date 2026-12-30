#!/usr/bin/env python3
"""Find Korean left in the game code and check the translation tables.

    python3 tools/check_i18n.py      # exit code 1 when something needs fixing

A Korean literal in code is fine only when it is itself a key of data/i18n/data.csv (item, person and
gate names used as ids; the UI translates them on display) or is listed in ALLOWED.
Needs ripgrep (rg).
"""
import csv
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HANGUL = re.compile("[가-힣]")
FORMAT = re.compile(r"%(?:%|[0-9.+\-]*[a-z])")
SLOT = re.compile(r"\{\w+\}")
## File → why its remaining Korean is not shown as is.
ALLOWED = {
    "scripts/core/i18n.gd": "language names",
    "scripts/ui/ui_style.gd": "glyph warm-up sample",
    "scripts/ui/inn_panel.gd": "skill name fragments used to pick an icon",
    "scripts/guildwar/guildwar_hud.gd": "short item names, Korean only",
    "scripts/ui/town_screen.gd": "drops 제 from 제2파티",
    "scripts/core/game_state.gd": "%d번째 구간: saved name, the results are keys",
}
SKIP_DATA = {"data/skills/skill_frames.json", "data/siege/gate_breach_patches.json", "data/design/member_stats.json"}


def literals(src: str):
    i = 0
    while i < len(src):
        c = src[i]
        if c == "#":
            i = src.find("\n", i) if "\n" in src[i:] else len(src)
        elif c in "\"'":
            q = c * 3 if src.startswith(c * 3, i) else c
            j = i + len(q)
            while not src.startswith(q, j):
                j += 2 if src[j] == "\\" else 1
            yield src.count("\n", 0, i) + 1, src[i + len(q):j]
            i = j + len(q)
        else:
            i += 1


def texts(node):
    if isinstance(node, dict):
        for v in node.values():
            yield from texts(v)
    elif isinstance(node, list):
        for v in node:
            yield from texts(v)
    elif isinstance(node, str) and HANGUL.search(node):
        yield node


def main() -> int:
    tables, bad = {}, []
    for name in ("strings", "data"):
        rows = list(csv.DictReader((ROOT / f"data/i18n/{name}.csv").open(encoding="utf-8")))
        tables[name] = {r["keys"]: r for r in rows}
        if len(tables[name]) != len(rows):
            bad.append(f"{name}.csv: duplicate keys")
        for r in rows:
            for lang in ("en", "zh_CN"):
                if not r[lang]:
                    bad.append(f"{name}.csv {r['keys']}: {lang} is empty")
                if HANGUL.search(r[lang]):
                    bad.append(f"{name}.csv {r['keys']}: Korean in {lang}")
                if FORMAT.findall(r["ko"]) != FORMAT.findall(r[lang]) and "%" in r["ko"] and name == "strings":
                    bad.append(f"{name}.csv {r['keys']}: {lang} changes the order or type of % arguments")
                if set(SLOT.findall(r["ko"])) != set(SLOT.findall(r[lang])):
                    bad.append(f"{name}.csv {r['keys']}: {lang} changes {{}} slots")

    found = subprocess.run(["rg", "-l", "[가-힣]", "scripts", "scenes", "-g", "*.gd", "-g", "*.tscn",
                            "-g", "!validate_*", "-g", "!capture_*", "-g", "!smoke_*", "-g", "!measure_*",
                            "-g", "!benchmark_*"], cwd=ROOT, capture_output=True, text=True).stdout.split()
    left, ids = 0, 0
    for f in sorted(found):
        for line, text in literals((ROOT / f).read_text(encoding="utf-8")):
            if not HANGUL.search(text):
                continue
            if text in tables["data"] or f in ALLOWED:
                ids += 1
            else:
                left += 1
                bad.append(f"{f}:{line}: {text}")
    code = "\n".join((ROOT / f).read_text(encoding="utf-8")
                     for f in subprocess.run(["rg", "-l", "[A-Z]+_[A-Z]+", "scripts", "-g", "*.gd"], cwd=ROOT,
                                             capture_output=True, text=True).stdout.split()
                     if not f.endswith("core/i18n.gd"))
    for key in set(re.findall(r'\b(?:tr|I18n\.t)\("([A-Z0-9_]+)"\)', code)) - set(tables["strings"]):
        bad.append(f"code uses {key}, which strings.csv does not have")
    for key in sorted(k for k in tables["strings"] if f'"{k}"' not in code and not k.startswith("SIEGE_SHORT_")):
        bad.append(f"strings.csv {key}: not used in code")

    missing = 0
    for path in sorted((ROOT / "data").rglob("*.json")):
        if str(path.relative_to(ROOT)) in SKIP_DATA:
            continue
        for text in set(texts(json.loads(path.read_text(encoding="utf-8")))):
            if text not in tables["data"]:
                missing += 1
                bad.append(f"{path.relative_to(ROOT)}: no translation for {text!r}")

    print("\n".join(bad))
    print(f"i18n check: untranslated Korean in code {left}, internal names kept {ids}, "
          f"data text without translation {missing}, keys {len(tables['strings'])} + {len(tables['data'])}, "
          f"problems {len(bad)}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
