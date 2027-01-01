#!/bin/bash
# Release ビルドで本番 API URL が空なら失敗させる。値そのものはここへ書かない。
set -euo pipefail

release_configuration="Release"
if [ "${CONFIGURATION:-}" != "$release_configuration" ]; then
  exit 0
fi

url="${PAIRFIT_PRODUCTION_URL:-}"
url="$(printf '%s' "$url" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
if [ -z "$url" ] || [ "$url" = '$(PAIRFIT_PRODUCTION_URL)' ]; then
  echo "error: Release ビルドの本番 API URL が空です。PAIRFIT_PRODUCTION_URL を設定してください。"
  exit 1
fi
