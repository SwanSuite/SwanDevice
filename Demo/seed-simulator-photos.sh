#!/bin/bash
set -euo pipefail

device="${1:-booted}"
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

xcrun simctl addmedia "$device" \
    "$script_dir/Fixtures/swan-photo-circle.png" \
    "$script_dir/Fixtures/swan-photo-gear.png"
