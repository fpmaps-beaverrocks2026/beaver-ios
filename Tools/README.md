# 인식 정확도 도구

앱의 `BEAVERROCKS/Domain/Recognition/` 코드(정규화, 매칭, Vision OCR)를 Mac에서 그대로 컴파일해서, 간판 이미지로 정확도를 측정한다.

## 행사 부스 지도 매핑 갱신

새 IMDF를 번들에 넣고 저장소 루트에서 `python3 Tools/update_event_booth_units.py`를 실행한다.
`unit.geojson`의 `name.ko`를 부스 코드와 대조해 `event-booths.json`의 `unitID`를 갱신한다. 누락이나 중복이 있으면 오류로 종료한다.

## 1. 카탈로그 만들기

```sh
python3 Tools/build_catalog.py ~/Desktop/beaverrocks-2026-games
```

- `BEAVERROCKS/Resources/catalog.json`: 게임 목록 + 매칭 기준값 (`matching`)
- `BEAVERROCKS/Resources/GameArt/`: 상세 화면 대표 이미지
- 간판 이미지는 앱에 넣지 않는다. 평가용 간판은 아래 2번처럼 따로 렌더링한다.
- 현장에서 다르게 인쇄된 제목·약칭은 `catalog.json`의 `aliases`에 추가한다.

## 2. 간판 이미지 렌더링

`booth-signs.html`의 간판을 게임마다 4종(A 빨강/초록, B 주황/파랑)으로 저장한다.

```sh
swiftc -O Tools/render_signs.swift -o /tmp/render_signs
/tmp/render_signs ~/Desktop/beaverrocks-2026-games/booth-signs.html /tmp/signs
```

## 3. 정확도 평가

```sh
Tools/evaluate.sh /tmp/signs                          # 기본 6조건
Tools/evaluate.sh /tmp/signs --variants all           # 12조건 전부
Tools/evaluate.sh /tmp/signs --variants tiny,shake --verbose
Tools/evaluate.sh /tmp/signs --report /tmp/report.tsv
```

| 묶음 | 조건 |
|---|---|
| `basic` | `clean` 정면, `far` 화면 폭 40%, `tiny` 25%, `tilt` 비스듬히, `dark` 어둡고 흐림, `motion` 손떨림 |
| `harsh` | `occluded` 앞사람 머리가 가림, `glare` 조명 반사, `lowres` 720p + 강한 JPEG, `combo` 멀리+비스듬+어둡게 |
| `holdout` | `shake` 강한 세로 흔들림, `farShake` 멀리+흔들림 — 설정값을 고를 때 쓰지 않은 검증용 |

실제로 찍은 사진도 파일 이름을 `<게임 번호>-...jpg`로 바꿔 넣으면 같은 방식으로 평가된다.

### 지표

- **확정(오답)**: 정답이 있는데 다른 게임을 확정. 사용자에게 엉뚱한 모달이 뜬다.
- **모르는 간판 오인식**: 정답 게임을 목록에서 뺀 채로 같은 OCR 결과를 매칭했는데 무언가 확정된 비율.
  목록에 없는 간판(스폰서, 푸드 부스 등)을 비췄을 때 엉뚱한 게임이 뜨는 위험을 잰다. 0%를 유지하는 것이 기준.
- **후보만**: "혹시 이 게임인가요?"로 보여준 경우.

### 실험 옵션

`--no-enhance`, `--no-sharpen`, `--no-upscale`, `--no-fallback`(중국어 재시도), `--no-custom-words`, `--no-correction`,
`--sharpness N --sharp-radius N`, `--dominance N --dominance-gap N`, `--languages zh-Hans,ko-KR,en-US`, `--save-dir DIR`(변형 이미지 저장)

### 2026-11-30 최종 결과 (간판 420장 × 12조건 = 5,040회)

| 조건 | 1순위 정답 | 확정(정답) | 확정(오답) | 후보만 | 실패 | 모르는 간판 오인식 |
|---|---|---|---|---|---|---|
| clean / far / tilt / dark | 100% | 100% | 0% | 0% | 0% | 0% |
| occluded / glare / lowres / combo | 100% | 100% | 0% | 0% | 0% | 0% |
| tiny | 100% | 99.5% | 0% | 0.5% | 0% | 0% |
| motion | 96.7% | 95.7% | 0% | 1.0% | 3.3% | 0% |
| farShake (검증) | 99.0% | 98.1% | 0% | 1.0% | 1.0% | 0% |
| shake (검증) | 87.9% | 75.7% | 0% | 8.3% | 16.0% | 0% |
| **전체** | **98.6%** | **97.4%** | **0%** | 0.9% | 1.7% | **0%** |

### 개선 기록

| 단계 | 변경 | 효과 |
|---|---|---|
| v1 | 자모 분해 + 부분 일치 편집 거리 | 기본 6조건 확정 96.3%, 오답 확정 1.3% |
| v2 | 장르 태그·행사 이름 제외, 한 줄은 한 게임에만, 짧은 키 엄격히, 한자 간판 중국어 재시도 | 오답 확정 0%, motion 외 100% |
| v3 | 실패 시 선명화(샤프닝 2.5/5) 후 재인식, 글자 영역 확대 재인식 | motion 82.4% → 95.7%, shake(검증) 59.5% → 71.4% |
| v4 | 공통 단어("프로젝트", "스튜디오")만 맞으면 감점 | 모르는 간판 오인식 0.3% → 0% |
| v5 | 압도적 1위 확정 (제목 0.65↑, 2위와 0.3↑, 줄이 길거나 다른 근거 있을 때) | shake 71.4% → 75.7%, 오인식 0% 유지 |
| v6 | 성능 최적화 때 넣은 "첫 읽기가 비면 중국어 재시도 생략"을 되돌림 | 흔들린 한자 간판 6장(97·98번) 복구. 위 표 수치와 5,040장 OCR 결과가 v5와 완전히 같음 (2026-11-30 재측정) |

앱 전용 (평가 도구로는 측정 불가, 실기기 확인 필요): 노출 시간 1/60초 제한, 자이로로 빠르게 움직이는 프레임 건너뛰기 + "잠깐 멈춰주세요" 안내.

## 4. 카메라 연속 프레임 시뮬레이션 (확정 속도)

간판마다 손에 든 카메라처럼 매번 다른 프레임 8장(크기·위치·기울기·흔들림·밝기 무작위)을 만들어
앱과 같은 순서(OCR → 재시도 규칙 → 프레임 합치기 → 안정화)로 돌리고, 확정 규칙별로 확정까지 걸린 시간을 비교한다.
기기 시간은 프레임당 0.33초, 재시도 단계당 0.25초로 가정한다.

```sh
Tools/sequence.sh /tmp/signs --scenario all --frames 8
```

### 2026-11-30 결과 (간판 210장 × 3상황)

| 상황 | 규칙 | 확정(정답) | 오답 | 모르는 간판 오인식 | 확정 시간 중앙값 / 90% |
|---|---|---|---|---|---|
| handheld | 기존 (3회 연속) | 99.5% | 0% | 0% | 0.99s / 0.99s |
| handheld | **확실하면 2회 + 프레임 합치기 (채택)** | 100% | 0% | 0% | **0.66s / 0.99s** |
| shaky | 기존 | 97.6% | 0% | 0% | 0.99s / 1.65s |
| shaky | **채택** | **100%** | 0% | 0% | 0.66s / 0.99s |
| far | 기존 | 98.6% | 0% | 0% | 0.99s / 1.57s |
| far | **채택** | **100%** | 0% | 0% | 0.66s / 0.99s |

- 확실한 일치: 점수 0.9 이상 + (제목 글자 8자 이상 또는 팀 이름·소개·부스 번호도 맞음).
- 프레임 합치기: 이번 프레임으로 확정 못 하면 최근 0.8초(최대 3프레임)의 줄과 합쳐 다시 매칭.
- "확실하면 1회"는 0.33s로 더 빠르지만, 지나가며 스친 부스도 바로 방문 기록되므로 채택하지 않았다
  (`DetectionStabilizer.strongHits`).

## 5. 매처 속도 측정

평가 리포트의 실제 OCR 줄로 `match()`를 반복 호출해 프레임당 시간을 잰다.

```sh
Tools/evaluate.sh /tmp/signs --report /tmp/report.tsv
swiftc -Onone -o /tmp/bench Tools/Bench/main.swift BEAVERROCKS/Domain/Recognition/{Catalog,OCRLine,TextNormalizer,TitleMatcher}.swift
/tmp/bench BEAVERROCKS/Resources/catalog.json /tmp/report.tsv
```

| 빌드 | 최적화 전 | 최적화 후 |
|---|---|---|
| Debug (`-Onone`, Xcode에서 실행할 때) | 26 ms/프레임 | 1.95 ms/프레임 |
| Release (`-O`) | 0.82 ms/프레임 | 0.29 ms/프레임 |

(M 시리즈 Mac 기준. 바뀐 점: 두 글자 묶음 역색인으로 비교할 키만 찾기, 편집 거리에서 힙 할당과 범위 반복문 제거)
