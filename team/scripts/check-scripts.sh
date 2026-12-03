#!/usr/bin/env bash
# 셸 스크립트 회귀 검사: `$이름` 바로 뒤에 한글(ASCII 아닌 바이트)이 붙은 줄을 찾는다.
# macOS bash 는 그 바이트를 변수 이름에 붙여 읽어 set -u 에서 죽는다 (CHANGELOG 2026-12-03). `${이름}` 으로 쓴다.
# 사용: bash check-scripts.sh [파일 또는 폴더...]   (인자 없으면 이 스크립트가 있는 폴더의 *.sh)
# 결과: 찾으면 `파일:줄: 내용` 을 stderr 로 내고 exit 1, 없으면 exit 0 (출력 없음).
set -euo pipefail
export LC_ALL=C
# `$` + 이름 + ASCII 아닌 바이트. `${`, `$1`, `$?` 는 이름 첫 글자가 아니라 걸리지 않는다.
PAT="$(printf '\\$[A-Za-z_][A-Za-z0-9_]*[\200-\377]')"

[ "$#" -gt 0 ] || set -- "$(cd "$(dirname "$0")" && pwd)"
files=()
for a in "$@"; do
  if [ -d "$a" ]; then
    for f in "$a"/*.sh; do [ -f "$f" ] && files+=("$f"); done
  else files+=("$a"); fi
done
[ "${#files[@]}" -gt 0 ] || exit 0

found=0
for f in "${files[@]}"; do
  # 주석 줄(공백 뒤 #)은 뺀다
  hits="$(grep -nE "$PAT" "$f" | grep -vE '^[0-9]+:[[:space:]]*#' || true)"
  [ -n "$hits" ] || continue
  found=1
  while IFS= read -r h; do echo "$f:$h" >&2; done <<< "$hits"
done
exit "$found"
