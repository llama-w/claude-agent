#!/usr/bin/env bash
# 볼트 작업을 herdr "memo" 워크스페이스의 사서(claude --agent librarian)에게 넘긴다 (노트 작성·폴더 배치·홈.md 갱신은 볼트 쪽 규칙을 따른다).
# 사용: bash ~/.claude/team/scripts/memo.sh "<요청>"     (기다리지 않고 보내기만 한다)
#       MEMO_WS=<라벨> 로 워크스페이스 이름을 바꿀 수 있다 (기본 memo)
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"; . "$DIR/_herdr.sh"
MSG="${1:?요청 내용}"; WS_LABEL="${MEMO_WS:-memo}"
ws="$("$H" workspace list | "$PY" -c 'import sys,json
for w in json.load(sys.stdin)["result"]["workspaces"]:
    if w.get("label")==sys.argv[1]: print(w["workspace_id"]); break' "$WS_LABEL")"
[ -n "$ws" ] || { echo "herdr 워크스페이스 '$WS_LABEL' 이 없습니다. 볼트 폴더에서 herdr 워크스페이스를 만들고 'claude --agent librarian' 을 띄우세요." >&2; exit 1; }
pane="$("$H" pane list | "$PY" -c 'import sys,json
for p in json.load(sys.stdin)["result"]["panes"]:
    if p["workspace_id"]==sys.argv[1] and p.get("agent")=="claude": print(p["pane_id"]); break' "$ws")"
[ -n "$pane" ] || { echo "'$WS_LABEL' 워크스페이스에 claude 패널이 없습니다. 볼트 폴더에서 'claude --agent librarian' 을 띄우세요." >&2; exit 1; }
FROM="$(basename "$ROOT")"
"$H" agent prompt "$pane" "[$FROM 팀장 요청] $MSG" >/dev/null
echo "memo($pane)에 보냄"
