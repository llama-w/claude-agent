#!/usr/bin/env bash
# herdr 없이 개발자 ⇄ QA 순환을 돌리고 최종 결과 한 줄만 표준 출력으로 낸다 (cycle.sh 의 비대화형 판).
# 팀원을 매번 새 비대화형 프로세스(claude -p / codex exec)로 부른다. 패널·/clear·/model 이 필요 없다.
#
# 사용: run-cycle.sh <스펙 경로> <브리프 파일> <작업 폴더> [최대 수정 횟수=3, dev 가 codex 면 4]
#   작업 폴더에 dev-report.md, test-round-<N>.md, cycle.log 와 회차별 팀원 출력 로그(run-<번호>-<역할>.log)가 쌓인다.
#   DEV_ROLE / TEST_ROLE 로 쌍을 고른다 (기본 dev / qa). SKIP_DEV=1 + BASE=<구현 전 커밋> 은 cycle.sh 와 같다.
#   STEP_TIMEOUT(초, 기본 10800) 이 지나면 그 팀원 프로세스를 끝내고 DEV_ESCALATION. POLL(초, 기본 1)은 확인 간격.
#   CODEX_DISABLE=1 이면 codex 를 쓰지 않고 <기본 역할>-claude 행(예: qa-claude)으로 대체한다.
# 판정은 이번 호출에서 새로 쓰인 리포트 파일로만 한다 (이전 실행의 낡은 리포트는 무시).
#
# 종료 코드: 0 PASS / 2 MAX_ROUNDS / 3 SPEC_ISSUE / 4 DEV_ESCALATION
set -euo pipefail
SDIR="$(cd "$(dirname "$0")" && pwd)"; . "$SDIR/_members.sh"; . "$SDIR/_lock.sh"
SPEC="${1:?spec}"; BRIEF="${2:?brief}"; DIR="${3:?workdir}"
mkdir -p "$DIR"
DIR="$(cd "$DIR" && pwd)"; BRIEF="$(cd "$(dirname "$BRIEF")" && pwd)/$(basename "$BRIEF")"
DEV_REPORT="$DIR/dev-report.md"; LOG="$DIR/cycle.log"
STEP_TIMEOUT="${STEP_TIMEOUT:-10800}"; POLL="${POLL:-1}"
DEV_ROLE="${DEV_ROLE:-dev}"; TEST_ROLE="${TEST_ROLE:-qa}"
# 실패 대응 사다리는 cycle.sh 와 같다. 비대화형이라 /model 대신 다음 호출의 --model 만 바꾼다.
ESCALATE_AFTER="${ESCALATE_AFTER:-2}"; ESCALATE_MODEL="${ESCALATE_MODEL:-opus}"
HANDOFF_ROLE="${HANDOFF_ROLE:-dev-claude}"; HANDOFF_AT=""
OVERRIDE_ROLE=""   # 모델을 올린 역할
CHILD_PID=""; SEQ=0

log() { echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG" >&2; }
field() { grep -E "^$2:" "$1" 2>/dev/null | tail -1 | sed -E "s/^$2:[[:space:]]*//; s/[[:space:]].*//"; }
sum() { if [ -f "$1" ]; then cksum < "$1"; else echo none; fi; }

# --- 자식 프로세스 트리 정리 ---
# 순서: 트리의 PID 를 먼저 모은다 → TERM → 최대 KILL_GRACE 초 대기 → 남은 PID(와 그 사이 새로 뜬 후손)에 KILL → 자식 reap.
# PID 를 먼저 모으는 이유: 부모가 먼저 죽으면 손자의 PPID 가 바뀌어 트리로는 찾을 수 없다.
KILL_GRACE="${KILL_GRACE:-5}"
children_of() {  # pgrep 이 있으면 그것을, 없으면 ps 를 쓴다
  if command -v pgrep >/dev/null 2>&1; then pgrep -P "$1" 2>/dev/null || true
  else ps -A -o pid= -o ppid= 2>/dev/null | awk -v p="$1" '$2==p{print $1}' || true; fi
}
tree_pids() { local c; echo "$1"; for c in $(children_of "$1"); do tree_pids "$c"; done; }
# 살아 있는지: 아직 reap 하지 않은 좀비는 죽은 것으로 본다
is_alive() {
  kill -0 "$1" 2>/dev/null || return 1
  case "$(ps -o stat= -p "$1" 2>/dev/null | tr -d ' ')" in Z*) return 1 ;; esac
  return 0
}
any_alive() { local q; for q in "$@"; do is_alive "$q" && return 0; done; return 1; }
terminate_tree() {
  local root="$1" pids q i extra
  pids="$(tree_pids "$root" | tr '\n' ' ')"
  for q in $pids; do kill -TERM "$q" 2>/dev/null || true; done
  i=0
  while any_alive $pids && [ "$i" -lt $(( KILL_GRACE * 10 )) ]; do sleep 0.1; i=$((i + 1)); done
  if any_alive $pids; then
    extra=""; for q in $pids; do is_alive "$q" && extra="$extra $(tree_pids "$q" | tr '\n' ' ')"; done
    for q in $pids $extra; do kill -KILL "$q" 2>/dev/null || true; done
  fi
  wait "$root" 2>/dev/null || true
}
# 정리 중에 신호가 또 와도 끝까지 마친다
cleanup() {
  trap '' INT TERM
  [ -n "$CHILD_PID" ] && terminate_tree "$CHILD_PID"
  CHILD_PID=""; lock_release
}
lock_acquire "run-cycle-$(basename "$DIR")"
trap cleanup EXIT

# codex 사용 가능 판정: 명령이 있고 로그인 상태이고 CODEX_DISABLE 이 아니다
CODEX_OK=""
if [ "${CODEX_DISABLE:-}" != 1 ] && command -v codex >/dev/null 2>&1 && codex login status >/dev/null 2>&1; then CODEX_OK=1; fi
# resolve <역할>: 결과를 RESOLVED 에 둔다 (서브셸을 쓰지 않아 exit 가 그대로 전해진다).
#   codex 행인데 못 쓰면 <기본 역할>-claude 로 대체한다. 그 행이 없으면 경고 뒤 DEV_ESCALATION.
resolve() {
  local r="$1" fb
  RESOLVED="$r"
  [ "$(member_field "$r" cli)" = codex ] && [ -z "$CODEX_OK" ] || return 0
  fb="$(role_base "$r")-claude"
  if member_exists "$fb"; then
    log "$r 는 codex 인데 codex 를 쓸 수 없어 $fb 로 대체"; RESOLVED="$fb"; return 0
  fi
  log "경고: $r 는 codex 인데 codex 를 쓸 수 없고 대체 행 $fb 가 members.md 에 없다"
  echo "DEV_ESCALATION $r 대체 행 $fb 없음"; exit 4
}
RESOLVED=""; resolve "$DEV_ROLE"; DEV_ROLE="$RESOLVED"; resolve "$TEST_ROLE"; TEST_ROLE="$RESOLVED"
DEV_CLI="$(member_field "$DEV_ROLE" cli)"
if [ "$DEV_CLI" = codex ]; then MAX="${4:-4}"; else MAX="${4:-3}"; fi
FIXER="$DEV_ROLE"

# git 저장소가 아니면 커밋 범위 대신 개발자 리포트의 "수정한 파일" 목록으로 검증 범위를 정한다
if git rev-parse HEAD >/dev/null 2>&1; then GIT=1; else GIT=""; fi
head_rev() { [ -n "$GIT" ] && git rev-parse HEAD || echo "-"; }
range() { [ -n "$GIT" ] && echo "커밋 범위 $1..HEAD" || echo "개발자 리포트 $DEV_REPORT 의 '수정한 파일' 목록(git 저장소 아님)"; }
COMMIT_RULE="$([ -n "$GIT" ] && echo "작은 단위로 커밋하라." || echo "git 저장소가 아니므로 커밋하지 말고, 리포트에 '수정한 파일' 목록을 남겨라.")"

DEV_RULES="리포트 파일 $DEV_REPORT 에 쓰고(수정 회차는 끝에 덧붙임), 파일 마지막 줄을 'STATUS: DONE' | 'STATUS: DONE_WITH_CONCERNS' | 'STATUS: NEEDS_CONTEXT' | 'STATUS: BLOCKED' 중 하나로 끝내라. $COMMIT_RULE 응답은 한 줄 요약만."
brief_note() { echo "이번 태스크의 브리프: $BRIEF. 브리프가 제외한 인수 조건은 결함으로 올리지 마라."; }
test_rules() { echo "보고서는 $DIR/test-round-$1.md 에 쓰고 첫 줄을 'VERDICT: PASS' | 'VERDICT: FAIL' | 'VERDICT: SPEC_ISSUE' 중 하나로 시작하라. SPEC_ISSUE는 구현이 아니라 스펙 자체가 틀리거나 모순이라 개발자가 고칠 수 없는 경우에만 쓴다. Minor만 있으면 PASS. 응답은 한 줄 요약만."; }

# 호출할 모델: 올려 둔 역할이면 그 모델, 아니면 members.md 값
model_of() { if [ "$1" = "$OVERRIDE_ROLE" ]; then echo "$ESCALATE_MODEL"; else member_field "$1" model; fi; }
# build_cmd <역할> <마지막 메시지 파일>: CMD 배열을 만든다. 프롬프트는 항상 stdin 으로 준다.
#   claude: acceptEdits + 필요한 도구만 허용 (--dangerously-skip-permissions 는 쓰지 않는다). allowedTools 가 가변 인자라 프롬프트를 인자로 주지 않는다.
#   codex : exec 에는 --ask-for-approval 이 없어 -c approval_policy=never 로 QA 의 승인 요청을 없앤다. QA 만 danger-full-access (C1), 개발자는 workspace-write.
build_cmd() {
  local r="$1" last="$2" cli model effort
  cli="$(member_field "$r" cli)"; model="$(model_of "$r")"; effort="$(member_field "$r" effort)"
  case "$cli" in
    claude) CMD=(claude -p --agent "$(role_base "$r")" --model "$model"); [ -n "$effort" ] && CMD+=(--effort "$effort")
            CMD+=(--permission-mode acceptEdits --allowedTools "Bash Edit Write Read Grep Glob") ;;
    codex)  CMD=(codex exec -m "$model"); [ -n "$effort" ] && CMD+=(-c "model_reasoning_effort=$effort")
            if [ "$(role_base "$r")" = qa ]; then CMD+=(-s danger-full-access -c approval_policy=never); else CMD+=(-s workspace-write); fi
            CMD+=(--skip-git-repo-check -o "$last" -) ;;
    *) log "지원하지 않는 CLI: $cli ($r)"; echo "DEV_ESCALATION $r CLI 오류"; exit 4 ;;
  esac
}

# ask <역할> <리포트 파일> <판정 키 STATUS|VERDICT> <프롬프트> [새 리포트로 시작이면 fresh]
ask() {
  local role="$1" file="$2" key="$3" prompt="$4" fresh="${5:-}" before pf lf start rc=0
  SEQ=$((SEQ + 1)); pf="$DIR/.prompt-$SEQ.txt"; lf="$DIR/run-$SEQ-$role.log"
  if [ -n "$fresh" ] && [ -f "$file" ]; then mv -f "$file" "$file.prev"; fi
  before="$(sum "$file")"
  if [ "$(member_field "$role" cli)" = codex ]; then prompt="$(role_prompt "$role") $prompt"; fi
  printf '%s\n' "$prompt" > "$pf"
  build_cmd "$role" "$DIR/.last-$SEQ.txt"
  # 전역 규칙이 "herdr 안이면 팀장" 이라 자식에게는 HERDR_ENV 를 넘기지 않는다. stdin 은 프롬프트 파일(열어 둔 채 대기하지 않음).
  env -u HERDR_ENV "${CMD[@]}" < "$pf" > "$lf" 2>&1 &
  CHILD_PID=$!; start="$(date +%s)"
  log "$role 호출 (${CMD[0]}, 모델 $(model_of "$role")), 출력 로그: $lf"
  while kill -0 "$CHILD_PID" 2>/dev/null; do
    if [ $(( $(date +%s) - start )) -ge "$STEP_TIMEOUT" ]; then
      terminate_tree "$CHILD_PID"; CHILD_PID=""
      log "$role 시간 초과"; echo "DEV_ESCALATION $role 시간 초과"; exit 4
    fi
    sleep "$POLL"
  done
  wait "$CHILD_PID" || rc=$?; CHILD_PID=""
  rm -f "$pf"
  if [ "$(sum "$file")" != "$before" ] && [ -n "$(field "$file" "$key")" ]; then log "$role 완료 (종료 코드 $rc)"; return 0; fi
  log "$role 가 끝났는데(종료 코드 $rc) 새 리포트가 없음: $file (출력: $lf)"; echo "DEV_ESCALATION $role 리포트 없음: $file"; exit 4
}

dev_status() {
  local s; s="$(field "$DEV_REPORT" STATUS)"
  case "$s" in
    DONE|DONE_WITH_CONCERNS) log "개발자: $s" ;;
    *) log "개발자 에스컬레이션: ${s:-리포트 없음}"; echo "DEV_ESCALATION $DEV_REPORT"; exit 4 ;;
  esac
}

# 사다리 한 칸: 이번 FAIL 횟수($1)를 보고 다음 수정을 누가(FIXER), 어떤 모델로 할지 정한다
escalate() {
  local fails="$1"
  [ "$fails" -ge "$ESCALATE_AFTER" ] || return 0
  if [ "$DEV_CLI" = codex ] && [ -z "$HANDOFF_AT" ]; then
    log "같은 태스크 FAIL ${fails}회 → 다음 수정을 $HANDOFF_ROLE 에게 넘김"
    FIXER="$HANDOFF_ROLE"; HANDOFF_AT="$fails"
  elif [ -z "$OVERRIDE_ROLE" ] && { [ -z "$HANDOFF_AT" ] || [ "$fails" -gt "$HANDOFF_AT" ]; }; then
    log "같은 태스크 FAIL ${fails}회 → $FIXER 를 $ESCALATE_MODEL 로 올림"; OVERRIDE_ROLE="$FIXER"
  fi
  return 0
}

BASE="${BASE:-$(head_rev)}"
log "시작: spec=$SPEC base=${BASE:0:7}"
if [ -z "${SKIP_DEV:-}" ]; then
  ask "$DEV_ROLE" "$DEV_REPORT" STATUS "이전 대화 기억은 무시하고 이 요청만 수행. 브리프 $BRIEF 를 읽고 구현하라 (스펙 $SPEC). 브랜치를 바꾸지 마라. $DEV_RULES" fresh
fi
dev_status

round=1; FIX_BASE="$BASE"
while :; do
  REPORT="$DIR/test-round-$round.md"
  if [ "$round" -eq 1 ]; then
    SCOPE="$(range "$BASE") 전체를 스펙 $SPEC 의 인수 조건 기준으로 검증하라. $(brief_note) 개발자 리포트: $DEV_REPORT."
  else
    SCOPE="수정 $((round - 1))회차 재검증. 이전 보고서 $DIR/test-round-$((round - 1)).md 의 결함마다 ADDRESSED/NOT ADDRESSED를 판정하고, 수정 범위($(range "$FIX_BASE"))에서 새로 생긴 결함만 추가로 본다. 스펙: $SPEC. $(brief_note)"
  fi
  ask "$TEST_ROLE" "$REPORT" VERDICT "이전 대화 기억은 무시하고 이 요청만 수행. 브랜치를 바꾸지 마라. 코드 수정 금지. $SCOPE $(test_rules "$round")" fresh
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
  # 수정 회차의 개발자는 앞의 대화를 모르므로 브리프, 마지막 QA 보고서, 작업 범위, 리포트 경로를 모두 준다
  HANDOFF_NOTE=""
  [ "$FIXER" != "$DEV_ROLE" ] && HANDOFF_NOTE="앞의 개발자($DEV_ROLE)에게서 넘겨받은 태스크다 (앞의 회차 기록을 먼저 읽어라)."
  ask "$FIXER" "$DEV_REPORT" STATUS "이전 대화 기억은 무시하고 이 요청만 수행. 수정 ${round}회차: QA 보고서 $REPORT 의 Critical/Important 결함을 고쳐라 (Minor는 고치지 않는다). 브리프 $BRIEF, 스펙 $SPEC. 지금까지의 작업: $(range "$BASE"), 개발자 리포트 $DEV_REPORT (앞의 회차 기록을 먼저 읽어라). $HANDOFF_NOTE 브랜치를 바꾸지 마라. 새 테스트가 먼저 실패하는 것을 확인하고 고쳐라. $DEV_RULES"
  dev_status
  round=$((round + 1))
done
