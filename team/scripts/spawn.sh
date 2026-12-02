#!/usr/bin/env bash
# ~/.claude/team/members.md 표를 읽어 탭별로 팀원 패널을 만들고 각자의 CLI/모델로 띄운다.
# 이미 떠 있는 팀원은 건너뛴다. 팀장(lead)은 이 스크립트를 실행하는 메인 세션이다.
# 팀은 워크스페이스 단위다: 다른 워크스페이스의 같은 역할은 보지 않고, 이름은 "<워크스페이스 라벨>-<역할>" 로 짓는다.
# 사용: bash ~/.claude/team/scripts/spawn.sh [역할...]   (herdr 안, 팀장 패널, 프로젝트 메인 폴더에서)
#   역할을 주면 그 역할만 띄운다 (예: spawn.sh developer tester)
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"; . "$DIR/_herdr.sh"
LEAD="${HERDR_PANE_ID:?herdr 패널 안에서 실행하세요}"
MEMBERS="$DIR/../members.md"
ONLY=" $* "

j() { "$PY" -c "import sys,json;d=json.load(sys.stdin);print($1)"; }
pane_of() { agent_pane "$1" || true; }
split() { "$H" pane split "$1" --direction "$2" --cwd "$ROOT" | j 'd["result"]["pane"]["pane_id"]'; }
rows() { awk -F'|' '/^## 구성/{on=1;next} /^## /{on=0} on && /^\|/ {gsub(/ /,"",$2);gsub(/ /,"",$3);gsub(/ /,"",$4);gsub(/ /,"",$5); if($2!="" && $2!="역할" && $2 !~ /^-+$/) print $2,$3,$4,$5}' "$MEMBERS"; }
LEAD_TAB="$("$H" pane get "$LEAD" | j 'd["result"]["pane"]["tab_id"]')"
tab_by_label() { "$H" tab list | "$PY" -c 'import sys,json
for t in json.load(sys.stdin)["result"]["tabs"]:
    if t.get("label")==sys.argv[1] and t["tab_id"].split(":")[0]==sys.argv[2]: print(t["tab_id"]); break' "$1" "$HERDR_WORKSPACE_ID"; }
new_tab() { "$H" tab create --workspace "$HERDR_WORKSPACE_ID" --cwd "$ROOT" --label "$1" | j 'd["result"]["root_pane"]["pane_id"]'; }

start() {
  local role="$1" kind="$2" model="$3" pane="$4" name base; name="$(agent_name "$1")"
  base="${role%%-*}"   # developer-b → developer (병렬 쌍은 같은 역할 정의를 쓴다)
  case "$kind" in
    # 시작이 느리면 herdr 가 agent_not_ready 로 끝나지만 패널은 계속 뜬다 → 실패로 보지 않고 준비될 때까지 기다린다
    claude) "$H" agent start "$name" --kind claude --pane "$pane" -- --agent "$base" --model "$model" >/dev/null 2>&1               || "$H" agent wait "$pane" --until idle --until blocked --timeout 180000 >/dev/null 2>&1 || true ;;
    codex)
      "$H" agent start "$name" --kind codex --pane "$pane" -- -m "$model" >/dev/null
      "$H" agent prompt "$pane" "~/.claude/agents/$base.md 를 읽고 그 역할과 규칙을 이 세션 끝까지 따르라. 프로젝트 규칙은 CLAUDE.md 를 읽는다. 읽었으면 한 줄로 확인만 하라." --wait --until idle >/dev/null ;;
    *) echo "지원하지 않는 CLI: $kind ($role)" >&2; return 1 ;;
  esac
  echo "$name: $kind/$model @ $pane"
}

"$H" tab rename "$LEAD_TAB" "$(rows | awk '$1=="lead"{print $4}')" >/dev/null
CUR_TAB=""; LAST=""
while read -r role kind model tab; do
  if [ "$tab" != "$CUR_TAB" ]; then CUR_TAB="$tab"; LAST=""; fi
  if [ "$role" = lead ]; then LAST="$LEAD"; continue; fi
  p="$(pane_of "$role")"
  if [ -n "$p" ]; then echo "$role: 이미 실행 중 (건너뜀)"; LAST="$p"; continue; fi
  if [ "$ONLY" != "  " ] && [[ "$ONLY" != *" $role "* ]]; then continue; fi
  if [ -n "$LAST" ]; then
    pane="$(split "$LAST" right)"
  elif [ -n "$(tab_by_label "$tab")" ]; then
    echo "$tab 탭이 이미 있지만 기준 패널을 찾지 못했습니다. 탭을 정리하고 다시 실행하세요." >&2; exit 1
  else
    pane="$(new_tab "$tab")"
  fi
  LAST="$pane"
  start "$role" "$kind" "$model" "$pane"
done < <(rows)
"$H" tab focus "$LEAD_TAB" >/dev/null 2>&1 || true
