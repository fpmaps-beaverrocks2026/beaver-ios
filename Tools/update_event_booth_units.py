#!/usr/bin/env python3
"""새 IMDF의 부스 이름을 기준으로 event-booths.json의 unitID를 갱신한다."""

import argparse
import json
import re
from pathlib import Path
from stat import S_IMODE
from tempfile import TemporaryDirectory
from uuid import UUID

ROOT = Path(__file__).resolve().parent.parent
UNITS = ROOT / "Sources/IndoorMapComponents/Resources/SETEC.bundle/IMDF/unit.geojson"
BOOTHS = ROOT / "BEAVERROCKS/Resources/event-booths.json"


def normalize_code(code: str) -> str:
    match = re.fullmatch(r"B([0-9]+)", code)
    if match:
        return f"B{int(match[1]):02d}"
    return code


def match_units(units_path: Path, booths: list[dict]) -> dict[str, str]:
    booth_codes = {}
    for booth in booths:
        code = booth["code"]
        normalized = normalize_code(code)
        if normalized in booth_codes:
            raise ValueError(f"행사 부스 코드 중복 ({normalized}): {booth_codes[normalized]}, {code}")
        booth_codes[normalized] = code

    features = json.loads(units_path.read_text(encoding="utf-8"))["features"]
    seen_ids = set()
    matches = {}
    for unit in features:
        unit_id = unit["id"]
        uuid = UUID(unit_id)
        if uuid in seen_ids:
            raise ValueError(f"IMDF unit ID 중복: {unit_id}")
        seen_ids.add(uuid)

        name = (unit["properties"].get("name") or {}).get("ko")
        if not name:
            continue
        normalized = normalize_code(name)
        if normalized not in booth_codes:
            continue
        code = booth_codes[normalized]
        if code in matches:
            raise ValueError(f"IMDF 부스 코드 중복 ({code}): {matches[code]}, {unit_id}")
        matches[code] = unit_id

    missing = sorted(set(booth_codes.values()) - matches.keys())
    if missing:
        raise ValueError(f"IMDF에서 찾을 수 없는 부스 코드: {', '.join(missing)}")
    return matches


def write_booths(path: Path, booths: list[dict]) -> None:
    rows = ",\n".join(f"  {json.dumps(booth, ensure_ascii=False)}" for booth in booths)
    with TemporaryDirectory(dir=path.parent) as directory:
        temporary_path = Path(directory) / path.name
        temporary_path.write_text(f"[\n{rows}\n]\n", encoding="utf-8")
        temporary_path.chmod(S_IMODE(path.stat().st_mode))
        temporary_path.replace(path)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--units", type=Path, default=UNITS, help="IMDF unit.geojson 경로")
    parser.add_argument("--booths", type=Path, default=BOOTHS, help="event-booths.json 경로")
    args = parser.parse_args()

    try:
        booths = json.loads(args.booths.read_text(encoding="utf-8"))
        matches = match_units(args.units, booths)
        changed = 0
        for booth in booths:
            unit_id = matches[booth["code"]]
            if booth["unitID"] != unit_id:
                booth["unitID"] = unit_id
                changed += 1
        if changed:
            write_booths(args.booths, booths)
    except (OSError, ValueError, KeyError, TypeError) as error:
        parser.exit(1, f"오류: {error}\n")

    print(f"부스 {len(matches)}/{len(booths)}개 매칭, unitID {changed}개 변경")


if __name__ == "__main__":
    main()
