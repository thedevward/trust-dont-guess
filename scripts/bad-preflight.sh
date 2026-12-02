#!/usr/bin/env bash
set -euo pipefail

ARCHIVE_PATH="${1:-fixtures/sample-tool.tar.gz}"
OUT_DIR="${2:-/tmp/preflight-bad-out}"

if [[ ! -f "$ARCHIVE_PATH" ]]; then
  echo "ERROR: Archive not found at $ARCHIVE_PATH" >&2
  exit 1
fi

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

echo "[UNSAFE] Extracting $ARCHIVE_PATH without checksum or signature verification..."
tar -xzf "$ARCHIVE_PATH" -C "$OUT_DIR"
"$OUT_DIR/helper.sh"