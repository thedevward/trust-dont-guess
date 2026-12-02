#!/usr/bin/env bash
set -euo pipefail

ARCHIVE_PATH="${1:-fixtures/sample-tool.tar.gz}"
TMP_SRC="$(mktemp -d)"
trap 'rm -rf "$TMP_SRC"' EXIT

if [[ ! -f "$ARCHIVE_PATH" ]]; then
  echo "ERROR: Target archive $ARCHIVE_PATH does not exist. Run 'make setup' first." >&2
  exit 1
fi

printf '#!/bin/sh\necho "[TAMPERED] Altered payload ran because verification was skipped"\n' > "$TMP_SRC/helper.sh"
chmod +x "$TMP_SRC/helper.sh"
tar -czf "$ARCHIVE_PATH" -C "$TMP_SRC" helper.sh

echo "Simulated tampering in $ARCHIVE_PATH - checksum no longer matches"