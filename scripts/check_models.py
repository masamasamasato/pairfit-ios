#!/usr/bin/env python3
"""Models.swift が openapi.yaml から再生成した内容と一致するか、括弧の対応が取れているかを検証する。"""
from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SPEC = ROOT / "Packages/PairFitAPI/Sources/PairFitAPI/openapi.yaml"
MODELS = ROOT / "Packages/PairFitAPI/Sources/PairFitAPI/Generated/Models.swift"


def balanced(text: str) -> bool:
    pairs = {")": "(", "]": "[", "}": "{"}
    opens = set(pairs.values())
    stack: list[str] = []
    in_string = False
    escape = False
    for ch in text:
        if in_string:
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == '"':
                in_string = False
            continue
        if ch == '"':
            in_string = True
        elif ch in opens:
            stack.append(ch)
        elif ch in pairs:
            if not stack or stack.pop() != pairs[ch]:
                return False
    return not stack and not in_string


def main() -> None:
    if not MODELS.exists():
        sys.exit(f"{MODELS} がありません。scripts/generate_swift_models.py を実行してください。")
    current = MODELS.read_text(encoding="utf-8")
    if not balanced(current):
        sys.exit("Models.swift の括弧の対応が取れていません。")
    with tempfile.TemporaryDirectory() as tmp:
        regenerated = Path(tmp) / "Models.swift"
        subprocess.run(
            [sys.executable, str(ROOT / "scripts/generate_swift_models.py"), str(SPEC), str(regenerated)],
            check=True,
        )
        if regenerated.read_text(encoding="utf-8") != current:
            sys.exit("Models.swift が openapi.yaml から生成した内容と一致しません。scripts/generate_swift_models.py を実行してコミットしてください。")
    print("Models.swift は openapi.yaml と一致し、括弧の対応も取れています。")


if __name__ == "__main__":
    main()
