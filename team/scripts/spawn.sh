#!/usr/bin/env bash
# ~/.claude/team/members.md 표를 읽어 탭별로 팀원 패널을 만들고 각자의 CLI/모델로 띄운다.
# 이미 떠 있는 팀원은 건너뛴다. 팀장(chief)은 이 스크립트를 실행하는 메인 세션이다.
# 팀은 워크스페이스 단위다: 다른 워크스페이스의 같은 역할은 보지 않고, 이름은 "<워크스페이스 라벨>-<역할>" 로 짓는다.
# 사용: bash ~/.claude/team/scripts/spawn.sh [역할...]   (herdr 안, 팀장 패널, 프로젝트 메인 폴더에서)
#   역할을 주면 그 역할만 띄운다 (예: spawn.sh dev qa). 인자가 없으면 접미사 행(dev-b, dev-claude 등)은 건너뛴다.
#   CLI 인자는 _herdr.sh 의 launch_args 가 members.md 의 CLI·모델·effort 로 만든다.
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"; . "$DIR/_herdr.sh"
LEAD="${HERDR_PANE_ID:?herdr 패널 안에서 실행하세요}"
ONLY=" $* "

j() { "$PY" -c "import sys,json;d=json.load(sys.stdin);print($1)"; }
pane_of() { agent_pane "$1" || true; }
split() { "$H" pane split "$1" --direction "$2" --cwd "$ROOT" | j 'd["result"]["pane"]["pane_id"]'; }
# 「## 구성」 표의 역할 순서대로 "역할 CLI 모델 effort 탭" 을 낸다 (빈 effort 는 "-")
rows() {
  local r e
  for r in $(awk -F'|' '/^## 구성/{on=1;next} /^## /{on=0} on && /^\|/ {gsub(/ /,"",$2); if($2!="" && $2!="역할" && $2 !~ /^-+$/) print $2}' "$MEMBERS"); do
    e="$(member_field "$r" effort)"
    echo "$r $(member_field "$r" cli) $(member_field "$r" model) ${e:--} $(member_field "$r" tab)"
  done
}
LEAD_TAB="$("$H" pane get "$LEAD" | j 'd["result"]["pane"]["tab_id"]')"
tab_by_label() { "$H" tab list | "$PY" -c 'import sys,json
for t in json.load(sys.stdin)["result"]["tabs"]:
    if t.get("label")==sys.argv[1] and t["tab_id"].split(":")[0]==sys.argv[2]: print(t["tab_id"]); break' "$1" "$HERDR_WORKSPACE_ID"; }
new_tab() { "$H" tab create --workspace "$HERDR_WORKSPACE_ID" --cwd "$ROOT" --label "$1" | j 'd["result"]["root_pane"]["pane_id"]'; }

start() {
  local role="$1" kind="$2" model="$3" effort="$4" pane="$5" name; name="$(agent_name "$1")"
  launch_args "$role" "$kind" "$model" "$effort" || return 1
  case "$kind" in
    # 시작이 느리면 herdr 가 agent_not_ready 로 끝나지만 패널은 계속 뜬다 → 실패로 보지 않고 준비될 때까지 기다린다
    claude) "$H" agent start "$name" --kind claude --pane "$pane" -- "${ARGS[@]}" >/dev/null 2>&1               || "$H" agent wait "$pane" --until idle --until blocked --timeout 180000 >/dev/null 2>&1 || true ;;
    codex)
      "$H" agent start "$name" --kind codex --pane "$pane" -- "${ARGS[@]}" >/dev/null
      "$H" agent prompt "$pane" "$(role_prompt "$role")" --wait --until idle >/dev/null ;;
  esac
  echo "$name: $kind/$model${effort:+/$effort} @ $pane"
}

"$H" tab rename "$LEAD_TAB" "$(member_field chief tab)" >/dev/null
CUR_TAB=""; LAST=""
while read -r role kind model effort tab; do
  [ "$effort" = - ] && effort=""
  if [ "$tab" != "$CUR_TAB" ]; then CUR_TAB="$tab"; LAST=""; fi
  if [ "$role" = chief ]; then LAST="$LEAD"; continue; fi
  p="$(pane_of "$role")"
  if [ -n "$p" ]; then echo "$role: 이미 실행 중 (건너뜀)"; LAST="$p"; continue; fi
  if [ "$ONLY" != "  " ] && [[ "$ONLY" != *" $role "* ]]; then continue; fi
  # 접미사 행(dev-b, dev-claude, qa-claude …)은 필요할 때만: 역할을 직접 주거나 ensure_agent 가 부를 때
  if [ "$ONLY" = "  " ] && [ "$role" != "$(role_base "$role")" ]; then continue; fi
  if [ -n "$LAST" ]; then
    pane="$(split "$LAST" right)"
  elif [ -n "$(tab_by_label "$tab")" ]; then
    echo "$tab 탭이 이미 있지만 기준 패널을 찾지 못했습니다. 탭을 정리하고 다시 실행하세요." >&2; exit 1
  else
    pane="$(new_tab "$tab")"
  fi
  LAST="$pane"
  start "$role" "$kind" "$model" "$effort" "$pane"
done < <(rows)
"$H" tab focus "$LEAD_TAB" >/dev/null 2>&1 || true
