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
case "$url" in
  https://?*) ;;
  *://*)
    echo "error: Release ビルドの本番 API URL にホストがありません。https:// のあとにホストを書いてください。"
    exit 1
    ;;
  *)
    echo "error: Release ビルドの本番 API URL が途中で切れています。xcconfig では // がコメントになるので、https:/\$()/ の形で書いてください。"
    exit 1
    ;;
esac

case "$url" in
  *\?*|*\#*)
    echo "error: Release ビルドの本番 API URL に問い合わせや断片は書けません。https:// のあとにホストだけを書いてください。"
    exit 1
    ;;
esac

authority="${url#https://}"
authority="${authority%%/*}"
case "$authority" in
  *@*)
    echo "error: Release ビルドの本番 API URL のホストが不正です。https:// のあとにホストを書いてください。"
    exit 1
    ;;
esac

host="$authority"
port=""
case "$authority" in
  *:*)
    host="${authority%%:*}"
    port="${authority#*:}"
    if [ -z "$port" ]; then
      echo "error: Release ビルドの本番 API URL のポートが不正です。https:// のあとにホストを書いてください。"
      exit 1
    fi
    ;;
esac
if [ -z "$host" ]; then
  echo "error: Release ビルドの本番 API URL にホストがありません。https:// のあとにホストを書いてください。"
  exit 1
fi
case "$host" in
  *[!A-Za-z0-9.-]*)
    echo "error: Release ビルドの本番 API URL のホストが不正です。https:// のあとにホストを書いてください。"
    exit 1
    ;;
esac
case "$host" in
  *[A-Za-z0-9]*) ;;
  *)
    echo "error: Release ビルドの本番 API URL にホストがありません。https:// のあとにホストを書いてください。"
    exit 1
    ;;
esac
if [ -n "$port" ]; then
  minimum_port=1
  maximum_port=65535
  case "$port" in
    *[!0-9]*)
      echo "error: Release ビルドの本番 API URL のポートが不正です。https:// のあとにホストを書いてください。"
      exit 1
      ;;
  esac
  maximum_port_digits=5
  if [ "${#port}" -gt "$maximum_port_digits" ]; then
    echo "error: Release ビルドの本番 API URL のポートが不正です。https:// のあとにホストを書いてください。"
    exit 1
  fi
  if ! [ "$port" -ge "$minimum_port" ] || ! [ "$port" -le "$maximum_port" ]; then
    echo "error: Release ビルドの本番 API URL のポートが不正です。https:// のあとにホストを書いてください。"
    exit 1
  fi
fi
