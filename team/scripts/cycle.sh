#!/usr/bin/env bash
# 개발자 ⇄ QA 순환을 대신 돌리고 최종 결과만 팀장에게 돌려준다.
# 에이전트끼리 직접 호출하지 않는다 (서로 응답을 기다리다 멈추는 것을 막기 위해 이 스크립트가 중계한다).
#
# 사용: cycle.sh <스펙 경로> <브리프 파일> <작업 폴더> [최대 수정 횟수=3, dev 가 codex 면 4]
#   작업 폴더에 dev-report.md, test-round-<N>.md, cycle.log 가 쌓인다.
#   DEV_ROLE / TEST_ROLE 로 쌍을 고른다 (기본 dev / qa, 병렬 쌍은 dev-b / qa-b).
#   SKIP_DEV=1 이면 첫 구현을 건너뛰고 QA 검증부터 한다 (구현이 이미 끝난 경우). 이때 BASE=<구현 전 커밋> 을 함께 준다.
# 단계 완료는 herdr 대기가 아니라 리포트 파일로 판정한다 (herdr --wait 가 완료 신호를 놓쳐 30분 멈춘 적이 있다):
#   프롬프트를 보낸 뒤 리포트 파일이 새로 쓰이고 판정 줄(STATUS/VERDICT)이 생기고, 에이전트가 working 이 아니면 완료.
#   POLL(초, 기본 15)마다 확인한다. STEP_TIMEOUT(초, 기본 10800=3시간) 이 지나거나, 에이전트가 쉬는데 리포트가 안 써진 채 IDLE_GRACE(초, 기본 300)가 지나면 DEV_ESCALATION.
#
# 종료 코드: 0 PASS / 2 MAX_ROUNDS / 3 SPEC_ISSUE / 4 DEV_ESCALATION
set -euo pipefail
SDIR="$(cd "$(dirname "$0")" && pwd)"; . "$SDIR/_herdr.sh"; . "$SDIR/_lock.sh"
SPEC="${1:?spec}"; BRIEF="${2:?brief}"; DIR="${3:?workdir}"
mkdir -p "$DIR"
DIR="$(cd "$DIR" && pwd)"; BRIEF="$(cd "$(dirname "$BRIEF")" && pwd)/$(basename "$BRIEF")"
lock_acquire "cycle-$(basename "$DIR")"
DEV_REPORT="$DIR/dev-report.md"; LOG="$DIR/cycle.log"
STEP_TIMEOUT="${STEP_TIMEOUT:-10800}"; IDLE_GRACE="${IDLE_GRACE:-300}"
POLL="${POLL:-15}"; SETTLE="${SETTLE:-5}"
DEV_ROLE="${DEV_ROLE:-dev}"; TEST_ROLE="${TEST_ROLE:-qa}"
# 실패 대응 사다리 (같은 태스크의 FAIL 횟수 기준, 순환이 끝나면 members.md 의 원래 모델로 되돌린다):
#   dev 가 claude: FAIL 이 ESCALATE_AFTER(기본 2)번 → 다음 수정부터 개발자를 ESCALATE_MODEL(기본 opus)로 올린다.
#   dev 가 codex : FAIL 이 ESCALATE_AFTER번 → 다음 수정은 HANDOFF_ROLE(기본 dev-claude)에게 넘기고,
#                  그 뒤 FAIL 이 1번 더 쌓이면 넘겨받은 개발자를 ESCALATE_MODEL 로 올린다. 최대 수정 횟수 기본값은 4.
ESCALATE_AFTER="${ESCALATE_AFTER:-2}"; ESCALATE_MODEL="${ESCALATE_MODEL:-opus}"; ESCALATED=""
HANDOFF_ROLE="${HANDOFF_ROLE:-dev-claude}"; HANDOFF_AT=""
DEV_CLI="$(member_field "$DEV_ROLE" cli)"
if [ "$DEV_CLI" = codex ]; then MAX="${4:-4}"; else MAX="${4:-3}"; fi
FIXER="$DEV_ROLE"; USED="$DEV_ROLE $TEST_ROLE"

log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG" >&2; }
field() { grep -E "^$2:" "$1" 2>/dev/null | tail -1 | sed -E "s/^$2:[[:space:]]*//; s/[[:space:]].*//"; }

# git 저장소가 아니면 커밋 범위 대신 개발자 리포트의 "수정한 파일" 목록으로 검증 범위를 정한다
if git rev-parse HEAD >/dev/null 2>&1; then GIT=1; else GIT=""; fi
head_rev() { [ -n "$GIT" ] && git rev-parse HEAD || echo "-"; }
range() { [ -n "$GIT" ] && echo "커밋 범위 $1..HEAD" || echo "개발자 리포트 $DEV_REPORT 의 '수정한 파일' 목록(git 저장소 아님)"; }
COMMIT_RULE="$([ -n "$GIT" ] && echo "작은 단위로 커밋하라." || echo "git 저장소가 아니므로 커밋하지 말고, 리포트에 '수정한 파일' 목록을 남겨라.")"

DEV_RULES="리포트 파일 $DEV_REPORT 에 쓰고(수정 회차는 끝에 덧붙임), 파일 마지막 줄을 'STATUS: DONE' | 'STATUS: DONE_WITH_CONCERNS' | 'STATUS: NEEDS_CONTEXT' | 'STATUS: BLOCKED' 중 하나로 끝내라. $COMMIT_RULE 응답은 한 줄 요약만."
test_rules() { echo "보고서는 $DIR/test-round-$1.md 에 쓰고 첫 줄을 'VERDICT: PASS' | 'VERDICT: FAIL' | 'VERDICT: SPEC_ISSUE' 중 하나로 시작하라. SPEC_ISSUE는 구현이 아니라 스펙 자체가 틀리거나 모순이라 개발자가 고칠 수 없는 경우에만 쓴다. Minor만 있으면 PASS. 응답은 한 줄 요약만."; }

# GNU stat(-c, Linux/Git Bash) → BSD stat(-f, macOS) 순서로 시도
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }
agent_status() { "$H" agent list | "$PY" -c 'import sys,json
for a in json.load(sys.stdin)["result"]["agents"]:
    if a["pane_id"]==sys.argv[1]: print(a.get("agent_status","unknown")); break' "$1"; }

# ask <역할> <리포트 파일> <판정 키 STATUS|VERDICT> <프롬프트>
ask() {
  local role="$1" file="$2" key="$3" prompt="$4" pane before start idle_since=0 st
  pane="$(ensure_agent "$role")"; [ -n "$pane" ] || { log "$role 를 띄우지 못함 (spawn.sh $role)"; echo "DEV_ESCALATION $role 없음"; exit 4; }
  before="$(mtime "$file")"; start="$(date +%s)"
  "$H" agent prompt "$pane" "$prompt" >>"$LOG" 2>&1 || { log "$role 프롬프트 전송 실패"; echo "DEV_ESCALATION $role 전송 실패"; exit 4; }
  log "$role 에게 보냄 ($pane), 리포트 대기: $file"
  while :; do
    sleep "$POLL"
    st="$(agent_status "$pane")"
    if [ "$(mtime "$file")" -gt "$before" ] && [ -n "$(field "$file" "$key")" ] && [ "$st" != working ]; then
      sleep "$SETTLE"; log "$role 완료 ($st)"; return 0
    fi
    if [ "$st" = working ]; then idle_since=0
    elif [ "$idle_since" -eq 0 ]; then idle_since="$(date +%s)"
    elif [ $(( $(date +%s) - idle_since )) -ge "$IDLE_GRACE" ]; then
      log "$role 가 $st 상태인데 리포트가 갱신되지 않음"; echo "DEV_ESCALATION $role 리포트 없음: $file"; exit 4
    fi
    if [ $(( $(date +%s) - start )) -ge "$STEP_TIMEOUT" ]; then log "$role 시간 초과"; echo "DEV_ESCALATION $role 시간 초과"; exit 4; fi
  done
}

dev_status() {
  local s; s="$(field "$DEV_REPORT" STATUS)"
  case "$s" in
    DONE|DONE_WITH_CONCERNS) log "개발자: $s" ;;
    *) log "개발자 에스컬레이션: ${s:-리포트 없음}"; echo "DEV_ESCALATION $DEV_REPORT"; exit 4 ;;
  esac
}

set_model() {  # set_model <역할> <모델>: 떠 있는 Claude 세션의 모델을 /model 로 바꾼다 (codex 는 보내지 않는다)
  local pane; [ "$(member_field "$1" cli)" = claude ] || { log "$1 는 claude 가 아니라 모델을 바꾸지 않음"; return 0; }
  pane="$(agent_pane "$1")"; [ -n "$pane" ] || return 0
  "$H" agent prompt "$pane" "/model $2" >>"$LOG" 2>&1 || true; sleep "$SETTLE"; log "$1 모델 → $2"
}
restore_model() { [ -n "$ESCALATED" ] && set_model "$FIXER" "$(member_field "$FIXER" model)"; return 0; }
# 사다리 한 칸: 이번 FAIL 횟수($1)를 보고 다음 수정을 누가(FIXER), 어떤 모델로 할지 정한다
escalate() {
  local fails="$1"
  [ "$fails" -ge "$ESCALATE_AFTER" ] || return 0
  if [ "$DEV_CLI" = codex ] && [ -z "$HANDOFF_AT" ]; then
    log "같은 태스크 FAIL ${fails}회 → 다음 수정을 $HANDOFF_ROLE 에게 넘김"
    ensure_agent "$HANDOFF_ROLE" >/dev/null || { log "$HANDOFF_ROLE 를 띄우지 못함"; echo "DEV_ESCALATION $HANDOFF_ROLE 없음"; exit 4; }
    FIXER="$HANDOFF_ROLE"; HANDOFF_AT="$fails"; USED="$USED $HANDOFF_ROLE"
  elif [ -z "$ESCALATED" ] && { [ -z "$HANDOFF_AT" ] || [ "$fails" -gt "$HANDOFF_AT" ]; }; then
    log "같은 태스크 FAIL ${fails}회 → $FIXER 를 $ESCALATE_MODEL 로 올림"; set_model "$FIXER" "$ESCALATE_MODEL"; ESCALATED=1
  fi
  return 0
}
# 끝나면(PASS·실패·에스컬레이션 모두) 모델을 되돌리고, 쓴 개발자·QA 패널의 대화를 비운다(패널은 남김). 판단에 필요한 것은 리포트 파일에 남아 있다.
trap 'lock_release; restore_model; reset_agent $USED' EXIT
BASE="${BASE:-$(head_rev)}"
log "시작: spec=$SPEC base=${BASE:0:7}"
if [ -z "${SKIP_DEV:-}" ]; then
  ask "$DEV_ROLE" "$DEV_REPORT" STATUS "이전 대화 기억은 무시하고 이 요청만 수행. 브리프 $BRIEF 를 읽고 구현하라 (스펙 $SPEC). 브랜치를 바꾸지 마라. $DEV_RULES"
fi
dev_status

round=1; FIX_BASE="$BASE"
while :; do
  REPORT="$DIR/test-round-$round.md"
  if [ "$round" -eq 1 ]; then
    SCOPE="$(range "$BASE") 전체를 스펙 $SPEC 의 인수 조건 기준으로 검증하라. 개발자 리포트: $DEV_REPORT."
  else
    SCOPE="수정 $((round - 1))회차 재검증. 이전 보고서 $DIR/test-round-$((round - 1)).md 의 결함마다 ADDRESSED/NOT ADDRESSED를 판정하고, 수정 범위($(range "$FIX_BASE"))에서 새로 생긴 결함만 추가로 본다. 스펙: $SPEC."
  fi
  ask "$TEST_ROLE" "$REPORT" VERDICT "이전 대화 기억은 무시하고 이 요청만 수행. 브랜치를 바꾸지 마라. 코드 수정 금지. $SCOPE $(test_rules "$round")"
  verdict="$(field "$REPORT" VERDICT)"
  log "QA ${round}회차: ${verdict:-보고서 없음}"
  case "$verdict" in
    PASS) echo "PASS $REPORT"; exit 0 ;;
    SPEC_ISSUE) echo "SPEC_ISSUE $REPORT"; exit 3 ;;
    FAIL) ;;
    *) echo "DEV_ESCALATION QA 보고서 형식 오류: $REPORT"; exit 4 ;;
  esac
  if [ "$round" -gt "$MAX" ]; then echo "MAX_ROUNDS $REPORT"; exit 2; fi
  FIX_BASE="$(head_rev)"
  escalate "$round"
  # 넘겨받은 개발자는 앞의 대화를 모르므로 지금까지의 작업 범위와 리포트 경로를 함께 준다
  HANDOFF_NOTE=""
  [ "$FIXER" != "$DEV_ROLE" ] && HANDOFF_NOTE="앞의 개발자($DEV_ROLE)에게서 넘겨받은 태스크다. 지금까지의 작업: $(range "$BASE"), 개발자 리포트 $DEV_REPORT (앞의 회차 기록을 먼저 읽어라)."
  ask "$FIXER" "$DEV_REPORT" STATUS "이전 대화 기억은 무시하고 이 요청만 수행. 수정 ${round}회차: QA 보고서 $REPORT 의 Critical/Important 결함을 고쳐라 (Minor는 고치지 않는다). 브리프 $BRIEF, 스펙 $SPEC. $HANDOFF_NOTE 브랜치를 바꾸지 마라. 새 테스트가 먼저 실패하는 것을 확인하고 고쳐라. $DEV_RULES"
  dev_status
  round=$((round + 1))
done
