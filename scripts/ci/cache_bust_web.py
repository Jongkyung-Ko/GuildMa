#!/usr/bin/env python3
"""Rewrite Godot web export HTML for GitHub Pages cache-busting.

Keeps stable asset filenames (index.js / index.pck / index.wasm /
index.audio.worklet.js) and busts caches with ?v=<short-sha>.

Hash-renaming is intentionally avoided: Pages only keeps the latest
artifact, so a cached index.html pointing at a prior SHA 404s forever
and leaves users stuck on the Godot splash.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


def apply_cache_bust(root: Path, short: str) -> None:
    html_path = root / "index.html"
    html = html_path.read_text(encoding="utf-8")

    # Stable names + query bust on the engine script.
    html = html.replace('src="index.js"', f'src="index.js?v={short}"')

    # Mobile browser chrome: dynamic viewport height + safe-area insets.
    html = html.replace(
        'content="width=device-width, user-scalable=no, initial-scale=1.0"',
        "content=\"width=device-width, user-scalable=no, initial-scale=1.0, viewport-fit=cover\"",
    )
    if "100dvh" not in html:
        html = html.replace(
            "html, body, #canvas {\n\tmargin: 0;\n\tpadding: 0;\n\tborder: 0;\n}",
            "html, body, #canvas {\n\tmargin: 0;\n\tpadding: 0;\n\tborder: 0;\n"
            "\twidth: 100%;\n\theight: 100%;\n\theight: 100dvh;\n}",
        )

    # Discourage HTML caching so deploys are picked up without a long wait.
    if 'http-equiv="Cache-Control"' not in html:
        html = html.replace(
            "<head>",
            "<head>\n"
            '\t<meta http-equiv="Cache-Control" content="no-cache, no-store, must-revalidate" />\n'
            '\t<meta http-equiv="Pragma" content="no-cache" />',
            1,
        )

    if "<!-- deploy:" not in html:
        html = html.replace("</head>", f"\t<!-- deploy:{short} -->\n\t</head>", 1)
    else:
        html = re.sub(r"<!-- deploy:[a-f0-9]+ -->", f"<!-- deploy:{short} -->", html)

    # Fetch wrapper: append ?v= to wasm/pck/worklet so browsers refetch after
    # deploy, while Godot FS paths stay clean (index.pck / index.wasm).
    bust_boot = f"""
\t\t<script>
(function () {{
\tconst GM_V = {short!r};
\tfunction gmBust(url) {{
\t\ttry {{
\t\t\tconst abs = new URL(url, window.location.href);
\t\t\tif (!/\\/index\\.(wasm|pck|audio\\.worklet\\.js)$/.test(abs.pathname)) {{
\t\t\t\treturn url;
\t\t\t}}
\t\t\tif (abs.searchParams.get('v') === GM_V) {{
\t\t\t\treturn url;
\t\t\t}}
\t\t\tabs.searchParams.set('v', GM_V);
\t\t\treturn abs.pathname + abs.search + abs.hash;
\t\t}} catch (err) {{
\t\t\treturn url;
\t\t}}
\t}}
\tconst _fetch = window.fetch.bind(window);
\twindow.fetch = function (input, init) {{
\t\tif (typeof input === 'string') {{
\t\t\tinput = gmBust(input);
\t\t}} else if (typeof Request !== 'undefined' && input instanceof Request) {{
\t\t\tconst next = gmBust(input.url);
\t\t\tif (next !== input.url) {{
\t\t\t\tinput = new Request(next, input);
\t\t\t}}
\t\t}}
\t\treturn _fetch(input, init);
\t}};
}})();
\t\t</script>
"""
    if "GM_V" not in html:
        html = html.replace(
            '<script src="index.js?v=',
            bust_boot + '<script src="index.js?v=',
            1,
        )

    # Progress UX: PCK is ~140MB; bar sits near ~20% (wasm share) for a long time.
    old_progress = """\t\t\t'onProgress': function (current, total) {
\t\t\t\tif (current > 0 && total > 0) {
\t\t\t\t\tstatusProgress.value = current;
\t\t\t\t\tstatusProgress.max = total;
\t\t\t\t} else {
\t\t\t\t\tstatusProgress.removeAttribute('value');
\t\t\t\t\tstatusProgress.removeAttribute('max');
\t\t\t\t}
\t\t\t},"""
    new_progress = """\t\t\t'onProgress': function (current, total) {
\t\t\t\tif (current > 0 && total > 0) {
\t\t\t\t\tstatusProgress.value = current;
\t\t\t\t\tstatusProgress.max = total;
\t\t\t\t\tconst mb = (n) => (n / 1048576).toFixed(1);
\t\t\t\t\tsetStatusNotice('게임 데이터 다운로드 중… ' + mb(current) + ' / ' + mb(total) + ' MB\\n처음 로딩은 네트워크에 따라 수 분이 걸릴 수 있습니다.');
\t\t\t\t\tstatusNotice.style.display = 'block';
\t\t\t\t} else {
\t\t\t\t\tstatusProgress.removeAttribute('value');
\t\t\t\t\tstatusProgress.removeAttribute('max');
\t\t\t\t}
\t\t\t},"""
    if old_progress in html:
        html = html.replace(old_progress, new_progress)

    html_path.write_text(html, encoding="utf-8")

    worklet = root / "index.audio.worklet.js"
    if not worklet.is_file() or worklet.stat().st_size <= 0:
        raise SystemExit("FAIL: missing index.audio.worklet.js")
    print(f"cache-bust ok → stable index.{{js,pck,wasm,audio.worklet.js}} ?v={short}")


def validate_web_build(root: Path, short: str) -> None:
    wasm = (root / "index.wasm").read_bytes()
    if wasm[:4] != b"\0asm":
        raise SystemExit(f"FAIL: bad WASM magic {wasm[:4]!r}")

    html = (root / "index.html").read_text(encoding="utf-8", errors="replace")
    needed = [
        f"index.js?v={short}",
        '"executable":"index"',
        "index.pck",
        "index.wasm",
        "GM_V",
    ]
    missing = [n for n in needed if n not in html]
    if missing:
        raise SystemExit(f"FAIL: index.html missing refs {missing}")
    if f"index-{short}." in html:
        raise SystemExit("FAIL: hashed asset filenames still referenced in HTML")
    if "GuildMaster Phase 2-1 Emulator" in html:
        raise SystemExit("FAIL: emulator HTML detected — wrong artifact")

    worklet = root / "index.audio.worklet.js"
    if not worklet.is_file() or worklet.stat().st_size <= 0:
        raise SystemExit("FAIL: missing index.audio.worklet.js")

    pck = (root / "index.pck").read_bytes()
    required = [b"NotoSansKR-Regular", b"NotoSansKR-Bold"]
    missing_fonts = [m.decode() for m in required if m not in pck]
    if missing_fonts:
        raise SystemExit(f"FAIL: missing font markers in index.pck: {missing_fonts}")
    if b"NotoSansKR-Variable" in pck:
        raise SystemExit("FAIL: variable font still present — use static OTF only")
    print("OK: stable names + ?v= cache-bust + worklet + static NotoSansKR in pck")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "command",
        choices=("bust", "validate"),
        help="bust = rewrite HTML; validate = check export artifact",
    )
    parser.add_argument(
        "--root",
        default="build/web",
        help="Godot web export directory (default: build/web)",
    )
    parser.add_argument(
        "--short-sha",
        required=True,
        help="7-char deploy marker / cache-bust token",
    )
    args = parser.parse_args(argv)

    root = Path(args.root)
    short = args.short_sha.strip()
    if len(short) < 7:
        raise SystemExit(f"FAIL: short-sha too short: {short!r}")

    required = [
        root / "index.html",
        root / "index.js",
        root / "index.pck",
        root / "index.wasm",
        root / "index.audio.worklet.js",
    ]
    for path in required:
        if not path.is_file() or path.stat().st_size <= 0:
            raise SystemExit(f"FAIL: missing or empty {path}")

    if args.command == "bust":
        apply_cache_bust(root, short)
    else:
        validate_web_build(root, short)
    return 0


if __name__ == "__main__":
    sys.exit(main())
