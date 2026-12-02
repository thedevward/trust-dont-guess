#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-}"

verify_archive() {
  local archive_path="$1"
  local checksum_path="$2"
  local out_dir="${3:-/tmp/preflight-good-out}"
  local archive_dir
  local archive_name

  if [[ ! -f "$archive_path" ]]; then
    echo "FAIL: Missing archive '$archive_path'" >&2
    exit 1
  fi
  if [[ ! -f "$checksum_path" ]]; then
    echo "FAIL: Missing checksum manifest '$checksum_path'" >&2
    exit 1
  fi

  archive_dir="$(cd "$(dirname "$archive_path")" && pwd)"
  archive_name="$(basename "$archive_path")"

  echo "[PRE-FLIGHT] Verifying SHA256 digest for $archive_name..."
  (
    cd "$archive_dir"
    sha256sum -c "$(basename "$checksum_path")"
  )

  rm -rf "$out_dir"
  mkdir -p "$out_dir"
  tar -xzf "$archive_path" -C "$out_dir"
  echo "[PRE-FLIGHT] Verified OK. Executing trusted helper..."
  "$out_dir/helper.sh"
}

verify_image() {
  local image_ref="${1:-cgr.dev/chainguard/static:latest}"
  local oidc_issuer="${2:-https://token.actions.githubusercontent.com}"
  local oidc_identity_regex="${3:-^https://github\.com/chainguard-images/images/\.github/workflows/release\.yaml@refs/heads/main$}"

  if ! command -v cosign >/dev/null 2>&1; then
    echo "FAIL: cosign is not installed or not in PATH." >&2
    exit 1
  fi

  echo "[PRE-FLIGHT] Verifying Cosign signature and OIDC claims for $image_ref..."
  cosign verify \
    --certificate-oidc-issuer="$oidc_issuer" \
    --certificate-identity-regexp="$oidc_identity_regex" \
    "$image_ref" >/dev/null

  echo "[PRE-FLIGHT] Signature, transparency proof, and OIDC claims verified for $image_ref."
}

case "$MODE" in
  archive)
    verify_archive "${2:-fixtures/sample-tool.tar.gz}" "${3:-fixtures/sample-tool.tar.gz.sha256}" "${4:-/tmp/preflight-good-out}"
    ;;
  image)
    verify_image \
      "${2:-cgr.dev/chainguard/static:latest}" \
      "${3:-https://token.actions.githubusercontent.com}" \
      "${4:-^https://github\.com/chainguard-images/images/\.github/workflows/release\.yaml@refs/heads/main$}"
    ;;
  *)
    echo "Usage: $0 {archive|image} [args...]" >&2
    exit 1
    ;;
esac