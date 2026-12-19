#!/bin/sh
# 카메라 연속 프레임 시뮬레이터를 빌드하고 실행한다. 앱의 Domain/Recognition/ 코드를 그대로 함께 컴파일한다.
#
# 사용법: Tools/sequence.sh <간판 이미지 폴더> [sequence 옵션...]
#   예: Tools/sequence.sh ~/signs --scenario all --frames 8
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${TMPDIR:-/tmp}/beaverrocks-sequence"
[ $# -ge 1 ] || { echo "usage: $0 <간판 이미지 폴더> [sequence 옵션...]" >&2; exit 2; }
SIGNS="$1"; shift

swiftc -O -o "$BIN" \
  "$ROOT/Tools/Sequence/main.swift" \
  "$ROOT/Tools/Shared/ToolSupport.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/Catalog.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/OCRLine.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/TextNormalizer.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/TitleMatcher.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/TextRecognizer.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/RecognitionPipeline.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/ImageEnhancer.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/DetectionStabilizer.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/FrameFusion.swift" \
  "$ROOT/BEAVERROCKS/Domain/Recognition/RetryGate.swift"

"$BIN" "$ROOT/BEAVERROCKS/Resources/catalog.json" "$SIGNS" "$@"
