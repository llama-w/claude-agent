#!/usr/bin/env bash
# 역할 에이전트에게 프롬프트를 보내고, 리포트 파일에 판정 줄이 생길 때까지 기다린다(herdr --wait 를 쓰지 않음).
# 사용: ask.sh <역할> <리포트 파일> <판정 키 STATUS|VERDICT> "<프롬프트>"
# 종료 코드: 0 완료 / 4 에스컬레이션(에이전트 없음, 리포트 없이 쉼, 시간 초과)
set -euo pipefail
SDIR="$(cd "$(dirname "$0")" && pwd)"; . "$SDIR/_herdr.sh"; . "$SDIR/_lock.sh"
ROLE="${1:?role}"; FILE="${2:?report}"; KEY="${3:?key}"; PROMPT="${4:?prompt}"
STEP_TIMEOUT="${STEP_TIMEOUT:-10800}"; IDLE_GRACE="${IDLE_GRACE:-300}"
log() { echo "[$(date +%H:%M:%S)] $*" >&2; }
mtime() { stat -c %Y "$1" 2>/dev/null || echo 0; }
field() { grep -E "^$2:" "$1" 2>/dev/null | tail -1 | sed -E "s/^$2:[[:space:]]*//"; }
agent_status() { "$H" agent list | "$PY" -c 'import sys,json
for a in json.load(sys.stdin)["result"]["agents"]:
    if a["pane_id"]==sys.argv[1]: print(a.get("agent_status","unknown")); break' "$1"; }
pane="$(ensure_agent "$ROLE")"; [ -n "$pane" ] || { log "$ROLE 를 띄우지 못함"; exit 4; }
# 끝나면 대화를 비운다(패널은 남김)
lock_acquire "ask-${ROLE}-$(basename "$(cd "$(dirname "$FILE")" 2>/dev/null && pwd || echo .)")"
trap 'lock_release; reset_agent "$ROLE"' EXIT
before="$(mtime "$FILE")"; start="$(date +%s)"; idle_since=0
"$H" agent prompt "$pane" "$PROMPT" >/dev/null || { log "$ROLE 전송 실패"; exit 4; }
log "$ROLE 에게 보냄 ($pane), 리포트 대기: $FILE"
while :; do
  sleep 15; st="$(agent_status "$pane")"
  if [ "$(mtime "$FILE")" -gt "$before" ] && [ -n "$(field "$FILE" "$KEY")" ] && [ "$st" != working ]; then
    log "$ROLE 완료 ($st): $KEY: $(field "$FILE" "$KEY")"; exit 0; fi
  if [ "$st" = working ]; then idle_since=0
  elif [ "$idle_since" -eq 0 ]; then idle_since="$(date +%s)"
  elif [ $(( $(date +%s) - idle_since )) -ge "$IDLE_GRACE" ]; then log "$ROLE $st, 리포트 없음"; exit 4; fi
  [ $(( $(date +%s) - start )) -lt "$STEP_TIMEOUT" ] || { log "$ROLE 시간 초과"; exit 4; }
done
