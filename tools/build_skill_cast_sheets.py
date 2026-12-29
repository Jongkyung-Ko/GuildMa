#!/usr/bin/env python3
"""Pack each hunt skill cast into one small sheet.

Run from the repo root after changing data/skills/skill_frames.json or its frames:
    python3 tools/build_skill_cast_sheets.py
Then import the project so Godot writes the .import files, set compress/mode=1 (lossy 0.92)
in the new ones, and import again. That keeps the web download small.

A cast used to load 12 large pictures every time it played, which froze the game.
Frames are trimmed to the area they share and large ones are halved: combat draws
them at about a third of their size anyway. The member info preview keeps the originals.
"""
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "data/skills/skill_frames.json"
DOC = ROOT / "data/skills/cast_sheets.json"
OUT = ROOT / "assets/sprites/skills/cast_sheets"
MAX_W = 2048
PAD = 1


def local(path: str) -> Path:
    return ROOT / path.removeprefix("res://")


def build(row: dict, name: str) -> dict:
    start = max(0, min(int(row.get("combat_from") or 0), len(row["frames"]) - 2))
    paths = [local(row["dir"]) / f for f in row["frames"][start:]]
    frames = [Image.open(p).convert("RGBA") for p in paths if p.exists()]
    width, height = frames[0].size
    boxes = [b for b in (f.getbbox() for f in frames) if b]
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    shrink = 2 if float(row.get("scale", 1 / 3)) < 0.6 else 1
    ## Even origin and size keep the halved picture on the original pixel grid.
    x0, y0 = x0 // 2 * 2, y0 // 2 * 2
    x1, y1 = x0 + (x1 - x0 + 1) // 2 * 2, y0 + (y1 - y0 + 1) // 2 * 2
    cell = ((x1 - x0) // shrink, (y1 - y0) // shrink)
    cols = min(len(frames), max(1, MAX_W // (cell[0] + PAD * 2)))
    rows = -(-len(frames) // cols)
    sheet = Image.new("RGBA", (cols * (cell[0] + PAD * 2), rows * (cell[1] + PAD * 2)))
    for i, frame in enumerate(frames):
        part = frame.crop((x0, y0, x1, y1))
        if shrink > 1:
            part = part.convert("RGBa").resize(cell, Image.LANCZOS).convert("RGBA")
        sheet.paste(part, (i % cols * (cell[0] + PAD * 2) + PAD, i // cols * (cell[1] + PAD * 2) + PAD))
    sheet.save(OUT / f"{name}.png", optimize=True)
    return {
        "sheet": f"res://assets/sprites/skills/cast_sheets/{name}.png",
        "count": len(frames), "cols": cols, "pad": PAD, "cell": list(cell),
        "size": [width, height], "offset": [x0, y0], "shrink": shrink,
    }


def main() -> None:
    doc = json.loads(SRC.read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    sheets = {}
    for sid, row in doc["skills"].items():
        sheets[row["dir"]] = build(row, sid)
    for member, skills in doc["members"].items():
        for sid, row in skills.items():
            if row["dir"] not in sheets:
                sheets[row["dir"]] = build(row, f"{member}__{sid}")
    keep = {Path(s["sheet"]).name for s in sheets.values()}
    for old in OUT.glob("*.png"):
        if old.name not in keep:
            old.unlink()
    DOC.write_text(json.dumps({"version": 1, "sheets": sheets}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(len(sheets), "sheets", sum(p.stat().st_size for p in OUT.glob("*.png")) // 1024, "KB")


if __name__ == "__main__":
    main()
