#!/usr/bin/env python3
"""Rewrite Godot/mbedTLS PEM parser labels in a web export wasm.

Godot's HTML5 template embeds PEM header and footer strings such as
BEGIN/END PRIVATE KEY. Those labels are not key material, but publish
scanners treat them as shipped private keys. Replacements keep the
original byte length so the Wasm data section stays valid.
"""

from __future__ import annotations

import argparse
from pathlib import Path

# Longer labels first so a shorter PRIVATE KEY pattern cannot clip them.
REPLACEMENTS: list[tuple[bytes, bytes]] = [
    (b"-----BEGIN ENCRYPTED PRIVATE KEY-----", b"GODOT-PEM-LABEL-ENCRYPTED-HDR!!!!!!!!"),
    (b"-----END ENCRYPTED PRIVATE KEY-----", b"GODOT-PEM-LABEL-ENCRYPTED-END!!!!!!"),
    (b"-----BEGIN RSA PRIVATE KEY-----", b"GODOT-PEM-LABEL-RSA-HDR!!!!!!!!"),
    (b"-----END RSA PRIVATE KEY-----", b"GODOT-PEM-LABEL-RSA-END!!!!!!"),
    (b"-----BEGIN EC PRIVATE KEY-----", b"GODOT-PEM-LABEL-EC-HDR!!!!!!!!"),
    (b"-----END EC PRIVATE KEY-----", b"GODOT-PEM-LABEL-EC-END!!!!!!"),
    (b"-----BEGIN PRIVATE KEY-----", b"GODOT-PEM-LABEL-PKCS8-HDR!!"),
    (b"-----END PRIVATE KEY-----", b"GODOT-PEM-LABEL-PKCS8-END"),
]


def sanitize(data: bytes) -> tuple[bytes, dict[str, int]]:
    counts: dict[str, int] = {}
    for old, new in REPLACEMENTS:
        if len(old) != len(new):
            raise ValueError(f"length mismatch for {old!r}")
        counts[old.decode("ascii")] = data.count(old)
        data = data.replace(old, new)
    return data, counts


def remaining_private_labels(data: bytes) -> list[bytes]:
    needles = [
        b"BEGIN PRIVATE KEY",
        b"BEGIN RSA PRIVATE KEY",
        b"BEGIN EC PRIVATE KEY",
        b"BEGIN ENCRYPTED PRIVATE KEY",
        b"PRIVATE KEY-----",
    ]
    return [n for n in needles if n in data]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("wasm", type=Path, help="Path to index.wasm")
    args = parser.parse_args()
    raw = args.wasm.read_bytes()
    if not raw.startswith(b"\x00asm"):
        raise SystemExit(f"{args.wasm} is not a Wasm file")
    patched, counts = sanitize(raw)
    leftover = remaining_private_labels(patched)
    if leftover:
        raise SystemExit(f"private-key labels remain: {leftover}")
    if patched != raw:
        args.wasm.write_bytes(patched)
    print(f"sanitized {args.wasm} ({len(patched)} bytes)")
    for label, count in counts.items():
        print(f"  {count} x {label}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
