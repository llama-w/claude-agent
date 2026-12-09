# herdr 바이너리 (Windows 는 PATH 에 없을 수 있다) / python3 가 없으면 python
H="${HERDR_BIN_PATH:-herdr}"
if command -v python3 >/dev/null 2>&1; then PY=python3; else PY=python; fi
# git 저장소가 아니면 현재 폴더를 루트로 쓴다
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
# herdr 는 Windows 프로그램이라 /c/... 경로를 못 알아듣는다 → C:/... 로 바꿔 넘긴다
command -v cygpath >/dev/null 2>&1 && ROOT="$(cygpath -m "$ROOT")"

# 팀은 워크스페이스 단위다 (프로젝트마다 워크스페이스 하나, 팀 하나).
# herdr 에이전트 이름은 전역이라 "<워크스페이스 라벨>-<역할>" 로 짓고, 부를 때는 이름이 아니라
# 현재 워크스페이스($HERDR_WORKSPACE_ID) 안에서 찾은 패널 ID 로 부른다.
# 예전 방식의 맨 이름("dev")도 같은 워크스페이스 안에 있으면 찾는다.
ws_label() { "$H" workspace list | "$PY" -c 'import sys,json
for w in json.load(sys.stdin)["result"]["workspaces"]:
    if w["workspace_id"]==sys.argv[1]: print(w.get("label") or w["workspace_id"]); break' "${HERDR_WORKSPACE_ID:?herdr 안에서 실행하세요}"; }
agent_name() { echo "$(ws_label)-$1"; }
agent_pane() { "$H" agent list | "$PY" -c 'import sys,json
ws,role,label=sys.argv[1:4]
for a in json.load(sys.stdin)["result"]["agents"]:
    if a.get("workspace_id")==ws and a.get("name") in (role, label+"-"+role): print(a["pane_id"]); break' "${HERDR_WORKSPACE_ID:?herdr 안에서 실행하세요}" "$1" "$(ws_label)"; }

# Git Bash(MSYS) 가 "/model" 같은 인자를 Windows 경로로 바꾸지 않게 한다
export MSYS_NO_PATHCONV=1

# 팀원 구성 표 (MEMBERS 로 바꿀 수 있다. 테스트용)
MEMBERS="${MEMBERS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/members.md}"
# member_field <역할> <cli|model|effort|tab>: members.md 「## 구성」 표에서 값을 읽는다.
#   표에 없는 역할의 cli 는 claude, 나머지 빈칸은 빈 문자열.
member_field() {
  local v
  v="$(awk -F'|' -v r="$1" -v c="$2" '/^## 구성/{on=1;next} /^## /{on=0}
    on && /^\|/ { for(i=2;i<=6;i++) gsub(/^[ \t]+|[ \t]+$/,"",$i)
      if($2==r){ if(c=="cli")print $3; else if(c=="model")print $4; else if(c=="effort")print $5; else if(c=="tab")print $6; exit } }' "$MEMBERS" 2>/dev/null)"
  [ -z "$v" ] && [ "$2" = cli ] && v=claude
  echo "$v"
}
# 역할 정의 이름: 접미사 행(dev-b, dev-claude)은 같은 역할 정의(dev)를 쓴다
role_base() { echo "${1%%-*}"; }
# role_prompt <역할>: codex 는 --agent 가 없어 첫 프롬프트로 역할 파일을 읽힌다
role_prompt() { echo "~/.claude/agents/$(role_base "$1").md 를 읽고 그 역할과 규칙을 이 세션 끝까지 따르라. 프로젝트 규칙은 CLAUDE.md 를 읽는다. 읽었으면 한 줄로 확인만 하라."; }
# launch_args <역할> <cli> <모델> <effort>: herdr agent start -- 뒤에 붙일 CLI 인자를 ARGS 배열에 만든다
launch_args() {
  case "$2" in
    claude) ARGS=(--agent "$(role_base "$1")" --model "$3"); [ -n "$4" ] && ARGS+=(--effort "$4") ;;
    codex)  ARGS=(-m "$3"); [ -n "$4" ] && ARGS+=(-c "model_reasoning_effort=$4")
            # QA 는 사람 없이 테스트·빌드·시뮬레이터를 돌려야 해서 승인 없이 실행한다 (저장소 밖 쓰기 필요). 코드 수정 금지는 역할 규칙으로 지킨다
            [ "$(role_base "$1")" = qa ] && ARGS+=(--ask-for-approval never --sandbox danger-full-access) ;;
    *) echo "지원하지 않는 CLI: $2 ($1)" >&2; return 1 ;;
  esac
  return 0
}
# 대화 비우기 명령: claude 는 /clear, codex 는 /new (새 대화)
clear_cmd() { [ "$1" = codex ] && echo "/new" || echo "/clear"; }

# 팀원 세션 수명: 일이 끝나면 패널은 그대로 두고 대화만 비운다(/clear). 컨텍스트가 쌓이지 않게 하려는 것.
#   KEEP_SESSIONS=1 이면 비우지 않는다. CLOSE_SESSIONS=1 이면 비우는 대신 패널을 닫는다.
# ensure_agent <역할>: 이 워크스페이스에 없으면 spawn.sh 로 띄우고 입력을 받을 수 있을 때까지 기다린 뒤 패널 ID 를 출력한다.
ensure_agent() {
  local p; p="$(agent_pane "$1")"
  if [ -z "$p" ]; then
    bash "$(dirname "${BASH_SOURCE[0]}")/spawn.sh" "$1" >&2 || return 1
    p="$(agent_pane "$1")"; [ -n "$p" ] || return 1
    "$H" agent wait "$p" --until idle --until blocked --timeout 180000 >/dev/null 2>&1 || true
  fi
  echo "$p"
}
# reset_agent <역할...>: 대화를 비운다. /clear 를 보내면 herdr 이름이 지워지므로 다시 붙인다.
#   codex 역할은 비운 뒤 역할을 잊으므로 role_prompt 를 다시 보낸다.
reset_agent() {
  [ -n "${KEEP_SESSIONS:-}" ] && return 0
  [ -n "${CLOSE_SESSIONS:-}" ] && { close_agent "$@"; return 0; }
  local r p cli
  for r in "$@"; do
    p="$(agent_pane "$r")"; [ -n "$p" ] || continue
    cli="$(member_field "$r" cli)"
    "$H" agent prompt "$p" "$(clear_cmd "$cli")" >/dev/null 2>&1 || continue
    "$H" agent wait "$p" --until idle --timeout 60000 >/dev/null 2>&1 || true
    if [ "$cli" = codex ]; then
      "$H" agent prompt "$p" "$(role_prompt "$r")" >/dev/null 2>&1 || true
      "$H" agent wait "$p" --until idle --timeout 120000 >/dev/null 2>&1 || true
    fi
    "$H" agent rename "$p" "$(agent_name "$r")" >/dev/null 2>&1 || true
    echo "$r 대화 비움 ($p)" >&2
  done
}
# close_agent <역할...>: 패널을 닫는다. 탭의 마지막 패널이면 탭도 같이 닫힌다 (herdr 동작).
close_agent() {
  local r p
  for r in "$@"; do
    p="$(agent_pane "$r")"
    [ -n "$p" ] && "$H" pane close "$p" >/dev/null 2>&1 && echo "$r 세션 닫음 ($p)" >&2
  done
  "$H" tab focus "${HERDR_TAB_ID:-}" >/dev/null 2>&1 || true
}
