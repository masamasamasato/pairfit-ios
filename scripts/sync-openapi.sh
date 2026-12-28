#!/usr/bin/env bash
# pairfit-swagger の main から openapi/openapi.yaml を取得し、Swift モデルを再生成する。
# OPENAPI_URL を指定すると、その URL から取得する。
set -euo pipefail
cd "$(dirname "$0")/.."

url="${OPENAPI_URL:-https://raw.githubusercontent.com/masamasamasato/pairfit-swagger/main/openapi/openapi.yaml}"
dest="Packages/PairFitAPI/Sources/PairFitAPI/openapi.yaml"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

curl -fsSL "$url" -o "$tmp"
mv "$tmp" "$dest"
trap - EXIT
python3 scripts/generate_swift_models.py
