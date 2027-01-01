#!/usr/bin/env python3
"""openapi.yaml の components.schemas から Swift のモデル（Codable / Sendable）を生成する。

出力先: Packages/PairFitAPI/Sources/PairFitAPI/Generated/Models.swift
標準ライブラリと PyYAML だけで動き、ubuntu-latest でも Xcode なしで再生成できる。
プロパティ名は JSON のキー（snake_case）をそのまま使うため、CodingKeys は不要。
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

try:
    import yaml
except ImportError:  # pragma: no cover
    sys.exit("PyYAML が必要です: pip install pyyaml")

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SPEC = ROOT / "Packages/PairFitAPI/Sources/PairFitAPI/openapi.yaml"
DEFAULT_OUT = ROOT / "Packages/PairFitAPI/Sources/PairFitAPI/Generated/Models.swift"

SWIFT_KEYWORDS = {
    "associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func", "import",
    "init", "inout", "internal", "let", "open", "operator", "private", "protocol", "public",
    "rethrows", "static", "struct", "subscript", "typealias", "var", "break", "case",
    "continue", "default", "defer", "do", "else", "fallthrough", "for", "guard", "if", "in",
    "repeat", "return", "switch", "where", "while", "as", "Any", "catch", "false", "is",
    "nil", "super", "self", "Self", "throw", "throws", "true", "try", "Type", "Protocol",
}


def pascal(name: str) -> str:
    parts = [p for p in re.split(r"[^0-9A-Za-z]+", name) if p]
    out = "".join(p[:1].upper() + p[1:] for p in parts)
    if out and out[0].isdigit():
        out = "_" + out
    return out or "Value"


def ident(name: str) -> str:
    return f"`{name}`" if name in SWIFT_KEYWORDS else name


def swift_string(value: str) -> str:
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def doc_lines(description: str | None, indent: str) -> list[str]:
    if not description:
        return []
    lines = [line.strip() for line in str(description).strip().splitlines()]
    return [f"{indent}/// {line}" if line else f"{indent}///" for line in lines]


class Generator:
    def __init__(self, schemas: dict):
        self.schemas = schemas
        self.nullable_refs = {
            name for name, schema in schemas.items() if isinstance(schema, dict) and schema.get("nullable")
        }

    def ref_name(self, ref: str) -> str:
        prefix = "#/components/schemas/"
        if not ref.startswith(prefix):
            raise ValueError(f"未対応の $ref です: {ref}")
        name = ref[len(prefix):]
        if name not in self.schemas:
            raise ValueError(f"参照先のスキーマがありません: {ref}")
        return name

    def type_of(self, schema: dict, nested_name: str, nested: list[str], indent: str) -> tuple[str, bool]:
        """(Swift の型名, null を取りうるか) を返す。入れ子の型定義は nested に積む。"""
        nullable = bool(schema.get("nullable"))

        if "$ref" in schema:
            name = self.ref_name(schema["$ref"])
            return name, nullable or name in self.nullable_refs

        if "allOf" in schema:
            members = schema["allOf"]
            if len(members) == 1:
                inner, inner_nullable = self.type_of(members[0], nested_name, nested, indent)
                return inner, nullable or inner_nullable
            raise ValueError(f"要素が2つ以上の allOf は未対応です: {nested_name}")

        for key in ("oneOf", "anyOf"):
            if key in schema:
                raise ValueError(f"{key} は未対応です: {nested_name}")

        kind = schema.get("type")

        if "enum" in schema and kind in (None, "string"):
            self.nested_enum(nested_name, schema, nested, indent)
            return nested_name, nullable

        if kind == "string":
            return "String", nullable
        if kind == "integer":
            return "Int", nullable
        if kind == "number":
            return "Double", nullable
        if kind == "boolean":
            return "Bool", nullable
        if kind == "array":
            items = schema.get("items", {})
            item_type, item_nullable = self.type_of(items, nested_name + "Item", nested, indent)
            if item_nullable:
                item_type += "?"
            return f"[{item_type}]", nullable
        if kind == "object" or "properties" in schema or "additionalProperties" in schema:
            if "properties" in schema:
                self.struct(nested_name, schema, nested, indent)
                return nested_name, nullable
            extra = schema.get("additionalProperties")
            if isinstance(extra, dict):
                value_type, value_nullable = self.type_of(extra, nested_name + "Value", nested, indent)
                if value_nullable:
                    value_type += "?"
                return f"[String: {value_type}]", nullable
            return "[String: String]", nullable
        if kind is None:
            return "String", nullable
        raise ValueError(f"未対応の型です: {kind} ({nested_name})")

    def nested_enum(self, name: str, schema: dict, nested: list[str], indent: str) -> None:
        lines = doc_lines(schema.get("description"), indent)
        lines.append(f"{indent}public enum {ident(name)}: String, Codable, Sendable, CaseIterable {{")
        for value in schema["enum"]:
            if value is None:
                continue
            case = self.case_name(value)
            lines.append(f"{indent}    case {ident(case)} = {swift_string(str(value))}")
        lines.append(f"{indent}}}")
        nested.append("\n".join(lines))

    @staticmethod
    def case_name(value) -> str:
        text = str(value)
        if text.startswith("#"):
            return "hex" + text[1:].upper()
        parts = [p for p in re.split(r"[^0-9A-Za-z]+", text) if p]
        if not parts:
            return "unknown"
        first = parts[0]
        name = (first[:1].lower() + first[1:]) + "".join(p[:1].upper() + p[1:] for p in parts[1:])
        if name[0].isdigit():
            name = "_" + name
        return name

    def struct(self, name: str, schema: dict, out: list[str], indent: str) -> None:
        nested: list[str] = []
        props = schema.get("properties", {}) or {}
        required = set(schema.get("required", []) or [])
        fields: list[tuple[str, str, bool, str | None]] = []
        for prop, prop_schema in props.items():
            child_name = pascal(prop)
            if child_name in SWIFT_KEYWORDS or child_name == name:
                child_name += "Value"
            swift_type, nullable = self.type_of(prop_schema or {}, child_name, nested, indent + "    ")
            optional = nullable or prop not in required
            fields.append((prop, swift_type, optional, (prop_schema or {}).get("description")))

        lines = doc_lines(schema.get("description"), indent)
        lines.append(f"{indent}public struct {ident(name)}: Codable, Sendable, Equatable {{")
        for prop, swift_type, optional, description in fields:
            lines.extend(doc_lines(description, indent + "    "))
            lines.append(f"{indent}    public var {ident(prop)}: {swift_type}{'?' if optional else ''}")
        if fields:
            lines.append("")
            params = ", ".join(
                f"{ident(prop)}: {swift_type}{'? = nil' if optional else ''}"
                for prop, swift_type, optional, _ in fields
            )
            lines.append(f"{indent}    public init({params}) {{")
            for prop, _, _, _ in fields:
                bare = prop
                lines.append(f"{indent}        self.{ident(bare)} = {ident(bare)}")
            lines.append(f"{indent}    }}")
        if nested:
            lines.append("")
            lines.append("\n\n".join(nested))
        lines.append(f"{indent}}}")
        out.append("\n".join(lines))

    def top_level(self, name: str, schema: dict) -> str:
        out: list[str] = []
        kind = schema.get("type")
        if "$ref" in schema or "allOf" in schema:
            nested: list[str] = []
            swift_type, nullable = self.type_of(schema, name, nested, "")
            out.extend(nested)
            out.append(f"public typealias {ident(name)} = {swift_type}{'?' if nullable else ''}")
            return "\n\n".join(out)
        if "enum" in schema and kind in (None, "string"):
            self.nested_enum(name, schema, out, "")
            return out[0]
        if kind == "object" or "properties" in schema:
            self.struct(name, schema, out, "")
            return out[0]
        nested = []
        swift_type, _ = self.type_of({k: v for k, v in schema.items() if k != "nullable"}, name, nested, "")
        out.extend(doc_lines(schema.get("description"), ""))
        out.extend(nested)
        out.append(f"public typealias {ident(name)} = {swift_type}")
        return "\n\n".join(out)


def generate(spec_path: Path) -> str:
    spec = yaml.safe_load(spec_path.read_text(encoding="utf-8"))
    schemas = (spec.get("components") or {}).get("schemas") or {}
    if not schemas:
        raise SystemExit("components.schemas が見つかりません")
    gen = Generator(schemas)
    blocks = [gen.top_level(name, schema) for name, schema in schemas.items()]
    header = [
        "// このファイルは scripts/generate_swift_models.py が openapi.yaml から自動生成します。直接編集しないでください。",
        f"// スキーマ数: {len(schemas)}",
        "",
        "import Foundation",
        "",
    ]
    return "\n".join(header) + "\n" + "\n\n".join(blocks) + "\n"


def main() -> None:
    spec = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_SPEC
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_OUT
    text = generate(spec)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(text, encoding="utf-8")
    print(f"{spec} → {out}（{text.count(chr(10))} 行）")


if __name__ == "__main__":
    main()
