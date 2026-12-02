#!/usr/bin/env bash
# 이미 떠 있는 developer/tester 를 dev-team 탭으로 옮긴다 (나란히). cycle.sh 대기 중에는 실행하지 말 것.
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"; . "$DIR/_herdr.sh"
j() { "$PY" -c "import sys,json;d=json.load(sys.stdin);print($1)"; }
pane() { local p; p="$(agent_pane "$1")"; [ -n "$p" ] || { echo "$1 없음 (이 워크스페이스)" >&2; exit 1; }; echo "$p"; }
dev="$(pane developer)"; qa="$(pane tester)"
"$H" pane move "$dev" --new-tab >/dev/null
dev_tab="$("$H" pane get "$dev" | j 'd["result"]["pane"]["tab_id"]')"
"$H" tab rename "$dev_tab" dev-team >/dev/null
"$H" pane move "$qa" --tab "$dev_tab" --target-pane "$dev" --split right >/dev/null
"$H" tab focus "${HERDR_TAB_ID:?}" >/dev/null
echo "dev-team($dev_tab): developer=$dev | tester=$qa"
