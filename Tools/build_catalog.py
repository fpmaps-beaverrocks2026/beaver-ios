#!/usr/bin/env python3
"""games.json → 앱 번들 리소스 (catalog.json, 게임 대표 이미지)

사용법:
  python3 Tools/build_catalog.py <games 폴더>

- <games 폴더>: games.json 과 게임별 이미지 폴더가 있는 곳
- 간판 이미지는 앱에 넣지 않는다. 평가용 간판은 Tools/render_signs.swift 로 따로 렌더링한다.
"""
import argparse
import json
import re
import subprocess
from pathlib import Path

APP = Path(__file__).resolve().parent.parent / "BEAVERROCKS" / "Resources"
ART_MAX = 900        # 대표 이미지 긴 변(px)


def genres(text):
    return [p.strip() for p in re.split(r"[,·/]", text) if p.strip()]


def resize(src: Path, dst: Path, max_side: int):
    dst.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["sips", "-s", "format", "jpeg", "-s", "formatOptions", "70", "-Z", str(max_side), str(src), "--out", str(dst)],
        check=True, capture_output=True,
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("games_dir", type=Path)
    args = ap.parse_args()

    games = json.loads((args.games_dir / "games.json").read_text(encoding="utf-8"))
    out = []
    for g in games:
        no = g["no"]
        main = next(a["file"] for a in g["assets"] if a["kind"] == "main")
        art = f"art-{no:03d}.jpg"
        resize(args.games_dir / main, APP / "GameArt" / art, ART_MAX)
        out.append({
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
            "aliases": [],   # 현장에서 확인한 별칭을 여기에 추가
        })

    catalog = {
        "version": 1,
        "eventName": "BEAVERROCKS 2026",
        "matching": {"acceptScore": 0.75, "candidateScore": 0.55, "margin": 0.08, "dominance": 0.65, "dominanceGap": 0.3},
        "games": out,
    }
    (APP / "catalog.json").write_text(json.dumps(catalog, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"catalog.json: {len(out)}개 게임")


if __name__ == "__main__":
    main()
