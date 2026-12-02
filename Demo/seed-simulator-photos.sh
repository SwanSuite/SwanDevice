#!/bin/bash
set -euo pipefail

device="${1:-booted}"
fixture_dir=$(mktemp -d)
trap 'rm -rf "$fixture_dir"' EXIT

python3 - "$fixture_dir" <<'PY'
from pathlib import Path
import struct
import sys
import zlib

directory = Path(sys.argv[1])

def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

for name, color in (("blue", bytes((32, 90, 210))), ("orange", bytes((238, 140, 38)))):
    size = 96
    header = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    pixels = (b"\x00" + color * size) * size
    (directory / f"swan-photo-{name}.png").write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b"")
    )
PY

xcrun simctl addmedia "$device" "$fixture_dir/swan-photo-blue.png" "$fixture_dir/swan-photo-orange.png"
