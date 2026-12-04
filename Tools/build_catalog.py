#!/usr/bin/env python3
"""games.json → 앱 번들 리소스 (catalog.json, 게임 대표 이미지)

사용법:
  python3 Tools/build_catalog.py <games 폴더> [--booth-units <배치표.json>]

- <games 폴더>: games.json 과 게임별 이미지 폴더가 있는 곳
- --booth-units: 게임 번호 → 실내 지도 unit id 배치표 ({"1": "<unit uuid>", ...}).
  지도 패키지 SETEC.bundle 의 「게임 부스」 unit 인지 확인한 뒤 각 게임의 unitId 로 넣는다.
  배치표에 없는 게임은 unitId 를 넣지 않는다 (앱은 지도 탭으로만 옮긴다).
- 간판 이미지는 앱에 넣지 않는다. 평가용 간판은 Tools/render_signs.swift 로 따로 렌더링한다.
"""
import argparse
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "BEAVERROCKS" / "Resources"
UNITS = ROOT / "Sources" / "IndoorMapComponents" / "Resources" / "SETEC.bundle" / "IMDF" / "unit.geojson"
ART_MAX = 900        # 대표 이미지 긴 변(px)


def genres(text):
    return [p.strip() for p in re.split(r"[,·/]", text) if p.strip()]


def resize(src: Path, dst: Path, max_side: int):
    dst.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["sips", "-s", "format", "jpeg", "-s", "formatOptions", "70", "-Z", str(max_side), str(src), "--out", str(dst)],
        check=True, capture_output=True,
    )


def load_booth_units(path: Path, game_numbers):
    """배치표를 읽고, 모든 unit id 가 지도의 「게임 부스」인지와 중복이 없는지 확인한다."""
    table = {int(no): unit for no, unit in json.loads(path.read_text(encoding="utf-8")).items()}
    units = json.loads(UNITS.read_text(encoding="utf-8"))["features"]
    booths = {u["id"] for u in units if ((u["properties"].get("name") or {}).get("en") == "Game Booth")}
    unknown_games = sorted(set(table) - set(game_numbers))
    if unknown_games:
        raise SystemExit(f"games.json 에 없는 게임 번호: {unknown_games}")
    not_booths = sorted(no for no, unit in table.items() if unit not in booths)
    if not_booths:
        raise SystemExit(f"게임 부스 unit 이 아닌 id: 게임 {not_booths}")
    if len(set(table.values())) != len(table):
        raise SystemExit("같은 unit id 를 두 게임에 넣었습니다")
    return table


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("games_dir", type=Path)
    ap.add_argument("--booth-units", type=Path, help="게임 번호 → 지도 unit id 배치표 (JSON)")
    args = ap.parse_args()

    games = json.loads((args.games_dir / "games.json").read_text(encoding="utf-8"))
    catalog_path = APP / "catalog.json"
    existing = json.loads(catalog_path.read_text(encoding="utf-8")) if catalog_path.exists() else {}
    existing_games = {g["no"]: g for g in existing.get("games", [])}
    booth_units = (
        load_booth_units(args.booth_units, [g["no"] for g in games])
        if args.booth_units
        else {no: g["unitId"] for no, g in existing_games.items() if g.get("unitId")}
    )
    out = []
    for g in games:
        no = g["no"]
        main = next(a["file"] for a in g["assets"] if a["kind"] == "main")
        art = f"art-{no:03d}.jpg"
        resize(args.games_dir / main, APP / "GameArt" / art, ART_MAX)
        entry = {
            "no": no,
            "titleKo": g["gameKr"].strip(),
            "titleEn": g["gameEng"].strip(),
            "teamKo": g["teamKr"].strip(),
            "teamEn": g["teamEng"].strip(),
            "country": g["country"],
            "platform": g["platform"],
            "genres": genres(g["genre"]),
            "coreKo": g["coreKr"].strip(),
            "descKo": g["descKr"].strip(),
            "youtubeId": g.get("youtubeId") or None,
            "childFriendly": bool(g.get("childFriendly")),
            "art": art,
            "aliases": existing_games.get(no, {}).get("aliases", []),  # 현장에서 추가한 별칭 유지
        }
        if no in booth_units:
            entry["unitId"] = booth_units[no]
        out.append(entry)

    default_matching = {"acceptScore": 0.75, "candidateScore": 0.55, "margin": 0.08, "dominance": 0.65, "dominanceGap": 0.3}
    catalog = {
        "version": existing.get("version", 1),
        "eventName": existing.get("eventName", "BEAVERROCKS 2026"),
        "matching": existing.get("matching", default_matching),
        "games": out,
    }
    catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"catalog.json: {len(out)}개 게임, 지도 자리 {len(booth_units)}곳")


if __name__ == "__main__":
    main()
