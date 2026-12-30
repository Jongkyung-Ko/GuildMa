#!/usr/bin/env python3
"""Cut Noto Sans SC down to the characters the Chinese text needs and Noto Sans KR lacks.

    python3 tools/build_i18n_font.py DIR_WITH_NotoSansSC-Regular.otf_AND_-Bold.otf

Sources: https://github.com/notofonts/noto-cjk (Sans/SubsetOTF/SC). Run again after editing data/i18n/*.csv.
"""
import csv
import subprocess
import sys
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent


def main() -> None:
    src = Path(sys.argv[1])
    chars = {ord(c) for f in (ROOT / "data/i18n").glob("*.csv")
             for row in csv.DictReader(f.open(encoding="utf-8")) for c in row["zh_CN"]}
    for w in ("Regular", "Bold"):
        have = set(TTFont(ROOT / f"assets/fonts/NotoSansKR-{w}.otf").getBestCmap())
        need = sorted(c for c in chars if c not in have and c > 32)
        out = ROOT / f"assets/fonts/NotoSansSC-{w}-subset.otf"
        subprocess.run([sys.executable, "-m", "fontTools.subset", str(src / f"NotoSansSC-{w}.otf"),
                        "--unicodes=" + ",".join(f"{c:x}" for c in need), "--layout-features=",
                        "--no-hinting", "--desubroutinize", f"--output-file={out}"], check=True)
        missing = [chr(c) for c in need if c not in TTFont(out).getBestCmap()]
        print(out.name, len(need), "chars", out.stat().st_size // 1024, "KB, missing:", missing)


if __name__ == "__main__":
    main()
