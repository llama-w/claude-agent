#!/usr/bin/env bash
# 코드 그래프(graphify) 갱신. 코드만 AST 로 분석하므로 LLM 토큰을 쓰지 않는다.
# 사용: bash graph-update.sh [작업 루트=.]
#   - <루트>/graphify-out/ 이 없으면 아무것도 하지 않는다 (그래프를 쓰는 프로젝트에서만 돈다).
#   - 처음 만들 때는 FORCE=1 을 준다.
#   - 문서까지 넣으려면 /graphify 를 쓴다 (LLM 토큰이 든다, 사용자에게 먼저 묻는다).
set -euo pipefail
ROOT="${1:-.}"
DIR="$(cd "$(dirname "$0")" && pwd)"
if [ ! -d "$ROOT/graphify-out" ] && [ -z "${FORCE:-}" ]; then
  echo "graphify-out 없음: 건너뜀 ($ROOT)"; exit 0
fi
PY="$(command -v python3 || command -v python)"
"$PY" -c "import graphify" 2>/dev/null || { echo "graphify 미설치: pip install graphifyy" >&2; exit 1; }
cd "$ROOT"
PYTHONIOENCODING=utf-8 "$PY" "$DIR/graph_update.py" . 2>&1 | grep -vE "^\s*(AST extraction|warning:)" || true
