#!/usr/bin/env bash
# run-cycle.sh 단위 테스트 (스펙 .team/specs/headless-cycle.md AC1~AC4, AC6).
# claude·codex 는 PATH 앞의 가짜 명령이다. 실제 호출 없음, ~/.claude 도 쓰지 않는다 (CLAUDE_HOME=임시).
# 사용: bash tests/run-cycle.test.sh
set -uo pipefail
# 부모 순환이 넘긴 제어 환경변수를 상속하지 않는다 (케이스가 필요한 값만 직접 준다)
unset BASE SKIP_DEV CODEX_DISABLE DEV_ROLE TEST_ROLE ESCALATE_AFTER ESCALATE_MODEL HANDOFF_ROLE IDLE_GRACE KILL_GRACE MEMBERS POLL SETTLE STEP_TIMEOUT
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RUNCYCLE="$ROOT/team/scripts/run-cycle.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fail=0
pass() { echo "  ok   $*"; }
bad() { echo "  FAIL $*"; fail=1; }
check() { if [ "$2" = "$3" ]; then pass "$1"; else bad "$1: 기대 [$2] 실제 [$3]"; fi; }
has() { case "$3" in *"$2"*) pass "$1" ;; *) bad "$1: [$2] 없음 in [$3]" ;; esac; }
hasnt() { case "$3" in *"$2"*) bad "$1: [$2] 있으면 안 됨 in [$3]" ;; *) pass "$1" ;; esac; }

BIN="$TMP/bin"; mkdir -p "$BIN"
FAKE="$TMP/fake"          # 가짜 명령의 제어·기록 폴더
HOME_DIR="$TMP/home"; RUN="$HOME_DIR/team/run"
# 가짜 공통 동작: 호출을 기록하고, 프롬프트에 따라 개발자(STATUS) 또는 QA(VERDICT) 리포트를 쓴다.
cat > "$BIN/_act.sh" <<'EOS'
# _act <cli> <agent> <model> <flags...>  (프롬프트는 stdin)
cli="$1"; agent="$2"; model="$3"; shift 3
n=$(( $(cat "$FAKE/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$FAKE/n"
prompt="$(cat)"; printf '%s' "$prompt" > "$FAKE/prompt.$n"
case "$prompt" in *"VERDICT:"*) kind=qa ;; *) kind=dev ;; esac
echo "$n $cli kind=$kind agent=$agent model=$model herdr=${HERDR_ENV:-none} locks=$(ls "$CLAUDE_HOME"/team/run/*.pid 2>/dev/null | wc -l | tr -d ' ') flags=$*" >> "$FAKE/calls"
if [ -f "$FAKE/hang" ]; then
  echo $$ > "$FAKE/childpid"
  case "$(cat "$FAKE/hang")" in
    ignore) trap '' TERM; while :; do sleep 1; done ;;   # TERM 을 무시하는 직접 자식 (sleep 도 무시를 물려받는다)
    grand)  ( trap '' TERM; exec sleep 60 ) & echo $! > "$FAKE/gpid"; wait ;;   # 부모는 TERM 으로 죽고, TERM 을 무시하는 손자만 남는다
    *) sleep 60 ;;
  esac
  exit 0
fi
if [ "$kind" = qa ]; then
  f="$(printf '%s' "$prompt" | grep -oE '[^ ]*test-round-[0-9]+\.md' | tail -1)"
  q=$(( $(cat "$FAKE/qn" 2>/dev/null || echo 0) + 1 )); echo "$q" > "$FAKE/qn"
  v="$(sed -n "${q}p" "$FAKE/verdicts" 2>/dev/null)"; [ -n "$v" ] || v="$(tail -n 1 "$FAKE/verdicts")"
  printf 'VERDICT: %s\n본문\n' "$v" > "$f"
else
  f="$(printf '%s' "$prompt" | grep -oE '[^ ]*dev-report\.md' | head -1)"
  s="$(cat "$FAKE/dev_status" 2>/dev/null || echo DONE)"
  [ "$s" = none ] || printf '작업\nSTATUS: %s\n' "$s" >> "$f"
fi
exit 0
EOS
cat > "$BIN/claude" <<'EOS'
#!/usr/bin/env bash
agent=""; model=""; a=("$@")
for ((i=0;i<${#a[@]};i++)); do case "${a[$i]}" in --agent) agent="${a[$((i+1))]}" ;; --model) model="${a[$((i+1))]}" ;; esac; done
. "$(dirname "$0")/_act.sh" claude "$agent" "$model" "$@"
EOS
cat > "$BIN/codex" <<'EOS'
#!/usr/bin/env bash
if [ "${1:-}" = login ]; then exit "$(cat "$FAKE/codex_login_rc" 2>/dev/null || echo 0)"; fi
model=""; out=""; a=("$@")
for ((i=0;i<${#a[@]};i++)); do case "${a[$i]}" in -m) model="${a[$((i+1))]}" ;; -o) out="${a[$((i+1))]}" ;; esac; done
[ -z "$out" ] || echo "last" > "$out"
. "$(dirname "$0")/_act.sh" codex codex "$model" "$@"
EOS
chmod +x "$BIN/claude" "$BIN/codex"

members() {  # members <파일> <dev CLI> <dev 모델> [nofb: qa-claude 행 없음]
  {
    cat <<EOM
# 팀원 구성

## 구성

| 역할 | CLI | 모델 | effort | 탭 | 비고 |
|---|---|---|---|---|---|
| chief | claude | opus | | team-leader | 메인 |
| dev | $2 | $3 | | dev-team | |
| qa | codex | gpt-x | low | dev-team | |
| dev-claude | claude | sonnet | | dev-team | |
EOM
    [ "${4:-}" = nofb ] || echo '| qa-claude | claude | sonnet | high | dev-team | |'
  } > "$1"
}
MC="$TMP/members-claude.md"; members "$MC" claude sonnet
MX="$TMP/members-codex.md"; members "$MX" codex gpt-d
MN="$TMP/members-nofb.md"; members "$MN" claude sonnet nofb

# 작업 환경 새로 만들기: 임시 git 저장소 + 작업 폴더. 전역 변수 REPO WD
newenv() {
  rm -rf "$TMP/repo" "$FAKE" "$HOME_DIR"; mkdir -p "$TMP/repo" "$FAKE"
  ( cd "$TMP/repo" && git init -q && git -c user.email=a@b -c user.name=t commit -q --allow-empty -m init )
  echo "스펙" > "$TMP/repo/spec.md"; echo "브리프" > "$TMP/repo/brief.md"
  REPO="$TMP/repo"; WD="$TMP/repo/work"
  printf '%s\n' "${1:-PASS}" > "$FAKE/verdicts"
}
# run <members> [VAR=값...] -- [인자...]: 결과는 OUT(표준 출력), ERR(표준 오류), RC, LAST(출력 마지막 줄)
run() {
  local m="$1"; shift; local envs=("X_UNUSED=1")
  while [ "$#" -gt 0 ] && [ "$1" != -- ]; do envs+=("$1"); shift; done; shift
  ( cd "$REPO" && env PATH="$BIN:$PATH" FAKE="$FAKE" CLAUDE_HOME="$HOME_DIR" MEMBERS="$m" POLL=0.1 HERDR_ENV=1 "${envs[@]}" \
      bash "$RUNCYCLE" spec.md brief.md "$WD" "$@" >"$TMP/out" 2>"$TMP/err" )
  RC=$?
  OUT="$(cat "$TMP/out")"; ERR="$(cat "$TMP/err")"; LAST="$(tail -n 1 "$TMP/out")"
}
calls() { cat "$FAKE/calls" 2>/dev/null; }
ncalls() { calls | wc -l | tr -d ' '; }
nlock() { ls "$RUN"/*.pid 2>/dev/null | wc -l | tr -d ' '; }

echo "# AC1 경로별 종료 코드·리포트·로그"
newenv PASS; run "$MC" --
check ac1_pass_rc 0 "$RC"; has ac1_pass_last "PASS $WD/test-round-1.md" "$LAST"
check ac1_pass_report "VERDICT: PASS" "$(head -n 1 "$WD/test-round-1.md")"
has ac1_pass_devreport "STATUS: DONE" "$(cat "$WD/dev-report.md")"
has ac1_pass_cyclelog "QA 1회차: PASS" "$(cat "$WD/cycle.log")"
check ac1_calls "2" "$(ncalls)"
hasnt polish_no_such_file "No such file" "$ERR"
has polish_qa1_brief "$REPO/brief.md" "$(cat "$FAKE/prompt.2")"

newenv "FAIL
PASS"; run "$MC" --
check ac1_fail_pass_rc 0 "$RC"; has ac1_fail_pass_last "PASS $WD/test-round-2.md" "$LAST"
check ac1_fail_pass_calls "4" "$(ncalls)"
fixprompt="$(cat "$FAKE/prompt.3")"
has ac1_fixprompt_brief "$REPO/brief.md" "$fixprompt"
has ac1_fixprompt_qa_report "$WD/test-round-1.md" "$fixprompt"
has ac1_fixprompt_range_head "..HEAD" "$fixprompt"
has ac1_fixprompt_devreport "$WD/dev-report.md" "$fixprompt"
has polish_qa2_brief "$REPO/brief.md" "$(cat "$FAKE/prompt.4")"

newenv FAIL; run "$MC" -- 1
check ac1_max_rc 2 "$RC"; has ac1_max_last "MAX_ROUNDS $WD/test-round-2.md" "$LAST"
newenv SPEC_ISSUE; run "$MC" --
check ac1_spec_rc 3 "$RC"; has ac1_spec_last "SPEC_ISSUE $WD/test-round-1.md" "$LAST"
newenv PASS; echo BLOCKED > "$FAKE/dev_status"; run "$MC" --
check ac1_esc_rc 4 "$RC"; has ac1_esc_last "DEV_ESCALATION" "$LAST"
check ac1_esc_no_qa "1" "$(ncalls)"
newenv PASS; echo none > "$FAKE/dev_status"; run "$MC" --
check ac1_noreport_rc 4 "$RC"
# 낡은 리포트는 판정으로 읽지 않는다
newenv FAIL; mkdir -p "$WD"; printf 'STATUS: DONE\n' > "$WD/dev-report.md"; echo none > "$FAKE/dev_status"
run "$MC" --
check ac1_stale_dev_rc 4 "$RC"
newenv FAIL; mkdir -p "$WD"; printf 'VERDICT: PASS\n' > "$WD/test-round-1.md"; run "$MC" -- 0
check ac1_stale_qa_not_pass 2 "$RC"

newenv PASS; mkdir -p "$WD"; echo "STATUS: DONE" > "$WD/dev-report.md"; run "$MC" SKIP_DEV=1 BASE=abc1234 --
check ac1_skip_dev_rc 0 "$RC"; check ac1_skip_dev_calls "1" "$(ncalls)"
has ac1_skip_dev_base "abc1234..HEAD" "$(cat "$FAKE/prompt.1")"
newenv PASS; run "$MC" DEV_ROLE=dev-claude TEST_ROLE=qa-claude --
has ac1_roles_dev "agent=dev model=sonnet" "$(calls | sed -n 1p)"
has ac1_roles_qa "agent=qa model=sonnet" "$(calls | sed -n 2p)"
has ac1_effort_qa "--effort high" "$(calls | sed -n 2p)"
# git 저장소가 아니면 커밋 범위 대신 리포트 목록
newenv PASS; mkdir -p "$TMP/nogit"; REPO="$TMP/nogit"; echo s > "$REPO/spec.md"; echo b > "$REPO/brief.md"; WD="$REPO/work"; run "$MC" --
check ac1_nogit_rc 0 "$RC"; has ac1_nogit_prompt "git 저장소 아님" "$(cat "$FAKE/prompt.2")"
rm -rf "$TMP/nogit"
# 표준 출력은 결과 한 줄뿐, 단계 로그는 표준 오류
newenv PASS; run "$MC" --
check ac1_stdout_one_line 1 "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')"
has ac1_stderr_log "QA 1회차" "$ERR"

echo "# 권한·환경 플래그"
newenv PASS; run "$MC" --
c1="$(calls | sed -n 1p)"
has flags_claude_p "flags=-p" "$c1"; has flags_acceptEdits "--permission-mode acceptEdits" "$c1"
has flags_allowed "--allowedTools" "$c1"; hasnt flags_no_skip "dangerously" "$(calls)"
has flags_no_herdr "herdr=none" "$c1"
has flags_agent_model "agent=dev model=sonnet" "$c1"
c2="$(calls | sed -n 2p)"
has flags_qa_codex "codex kind=qa" "$c2"; has flags_qa_model "model=gpt-x" "$c2"
has flags_qa_effort "model_reasoning_effort=low" "$c2"; has flags_qa_sandbox "-s danger-full-access" "$c2"
has flags_qa_approval "approval_policy=never" "$c2"; has flags_qa_out "-o " "$c2"; hasnt flags_qa_no_dangerously "dangerously" "$c2"
has flags_codex_herdr_none "herdr=none" "$c2"
[ -s "$FAKE/prompt.1" ] && pass prompt_stdin_claude || bad prompt_stdin_claude
[ -s "$FAKE/prompt.2" ] && pass prompt_stdin_codex || bad prompt_stdin_codex
has codex_role_prompt "agents/qa.md" "$(cat "$FAKE/prompt.2")"
newenv PASS; run "$MX" --
c1="$(calls | sed -n 1p)"
has flags_dev_codex "codex kind=dev" "$c1"; has flags_dev_codex_sandbox "-s workspace-write" "$c1"

echo "# AC2 사다리"
newenv FAIL; run "$MC" --
check ac2_claude_rc 2 "$RC"
check ac2_claude_devs "sonnet sonnet opus opus" "$(calls | grep 'kind=dev' | sed -E 's/.*model=([a-z0-9.-]+) .*/\1/' | tr '\n' ' ' | sed 's/ $//')"
has ac2_claude_log "opus 로 올림" "$(cat "$WD/cycle.log")"
newenv FAIL; run "$MX" --
check ac2_codex_rc 2 "$RC"
check ac2_codex_devs "codex:gpt-d codex:gpt-d claude:sonnet claude:opus claude:opus" \
  "$(calls | grep 'kind=dev' | sed -E 's/^[0-9]+ ([a-z]+) .*model=([a-z0-9.-]+) .*/\1:\2/' | tr '\n' ' ' | sed 's/ $//')"
has ac2_codex_handoff_agent "agent=dev model=sonnet" "$(calls | grep 'kind=dev' | sed -n 3p)"
has ac2_codex_handoff_prompt "넘겨받은" "$(cat "$FAKE/prompt.5")"
has ac2_codex_log "dev-claude 에게 넘김" "$(cat "$WD/cycle.log")"
check ac2_codex_qa_rounds "5" "$(calls | grep -c 'kind=qa')"

echo "# AC3 잠금 파일"
newenv PASS; run "$MC" --
has ac3_lock_during "locks=1" "$(calls | sed -n 1p)"; check ac3_lock_after_pass 0 "$(nlock)"
newenv PASS; echo BLOCKED > "$FAKE/dev_status"; run "$MC" --
check ac3_lock_after_error 0 "$(nlock)"
# TERM: 가짜 개발자가 매달린 동안 스크립트에 TERM
newenv PASS; touch "$FAKE/hang"
( cd "$REPO" && exec env PATH="$BIN:$PATH" FAKE="$FAKE" CLAUDE_HOME="$HOME_DIR" MEMBERS="$MC" POLL=0.1 bash "$RUNCYCLE" spec.md brief.md "$WD" >"$TMP/out" 2>"$TMP/err" ) &
sp=$!
for _ in $(seq 1 50); do [ -s "$FAKE/childpid" ] && break; sleep 0.1; done
has ac3_lock_while_running "locks=1" "$(calls)"
kill -TERM "$sp"; wait "$sp" 2>/dev/null; rc=$?
if [ "$rc" != 0 ]; then pass ac3_term_rc; else bad ac3_term_rc; fi
check ac3_lock_after_term 0 "$(nlock)"
sleep 0.5; if kill -0 "$(cat "$FAKE/childpid")" 2>/dev/null; then bad ac3_term_child_killed; else pass ac3_term_child_killed; fi
# 시간 초과
newenv PASS; touch "$FAKE/hang"; run "$MC" STEP_TIMEOUT=1 --
check ac3_timeout_rc 4 "$RC"; has ac3_timeout_last "DEV_ESCALATION" "$LAST"; check ac3_lock_after_timeout 0 "$(nlock)"
sleep 0.5; if kill -0 "$(cat "$FAKE/childpid")" 2>/dev/null; then bad ac3_timeout_child_killed; else pass ac3_timeout_child_killed; fi
has ac3_timeout_log "시간 초과" "$(cat "$WD/cycle.log")"

echo "# AC3b TERM 을 무시하는 자식·손자 (KILL 승격)"
alive() { kill -0 "$1" 2>/dev/null; }
reap_fake() { local f p; for f in childpid gpid; do p="$(cat "$FAKE/$f" 2>/dev/null)"; [ -n "$p" ] && kill -9 "$p" 2>/dev/null; done; return 0; }
for mode in ignore grand; do
  newenv PASS; echo "$mode" > "$FAKE/hang"; rm -f "$FAKE/gpid"
  run "$MC" STEP_TIMEOUT=1 KILL_GRACE=1 --
  check "ac3b_${mode}_timeout_rc" 4 "$RC"; check "ac3b_${mode}_timeout_lock" 0 "$(nlock)"
  sleep 0.3
  if alive "$(cat "$FAKE/childpid")"; then bad "ac3b_${mode}_timeout_child_gone"; else pass "ac3b_${mode}_timeout_child_gone"; fi
  if [ -s "$FAKE/gpid" ]; then if alive "$(cat "$FAKE/gpid")"; then bad "ac3b_${mode}_timeout_grandchild_gone"; else pass "ac3b_${mode}_timeout_grandchild_gone"; fi; fi
  reap_fake
  # TERM
  newenv PASS; echo "$mode" > "$FAKE/hang"; rm -f "$FAKE/gpid"
  ( cd "$REPO" && exec env PATH="$BIN:$PATH" FAKE="$FAKE" CLAUDE_HOME="$HOME_DIR" MEMBERS="$MC" POLL=0.1 KILL_GRACE=1 bash "$RUNCYCLE" spec.md brief.md "$WD" >"$TMP/out" 2>"$TMP/err" ) &
  sp=$!
  for _ in $(seq 1 50); do [ -s "$FAKE/childpid" ] && break; sleep 0.1; done
  sleep 0.3; kill -TERM "$sp"; wait "$sp" 2>/dev/null; rc=$?
  check "ac3b_${mode}_term_rc" 143 "$rc"; check "ac3b_${mode}_term_lock" 0 "$(nlock)"
  sleep 0.3
  if alive "$(cat "$FAKE/childpid")"; then bad "ac3b_${mode}_term_child_gone"; else pass "ac3b_${mode}_term_child_gone"; fi
  if [ -s "$FAKE/gpid" ]; then if alive "$(cat "$FAKE/gpid")"; then bad "ac3b_${mode}_term_grandchild_gone"; else pass "ac3b_${mode}_term_grandchild_gone"; fi; fi
  reap_fake
  # Ctrl+C: python 이 SIGINT 기본 처리로 띄운 뒤 SIGINT 를 보낸다 (백그라운드 잡은 SIGINT 를 무시한 채 시작해서 셸에서는 못 보낸다)
  newenv PASS; echo "$mode" > "$FAKE/hang"; rm -f "$FAKE/gpid"
  irc="$(PATH="$BIN:$PATH" FAKE="$FAKE" CLAUDE_HOME="$HOME_DIR" MEMBERS="$MC" POLL=0.1 KILL_GRACE=1 python3 -I - "$RUNCYCLE" "$REPO" "$WD" "$FAKE" <<'PYEOF'
import os, signal, subprocess, sys, time
script, repo, wd, fake = sys.argv[1:5]
p = subprocess.Popen(["bash", script, "spec.md", "brief.md", wd], cwd=repo,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     preexec_fn=lambda: signal.signal(signal.SIGINT, signal.SIG_DFL))
for _ in range(100):
    if os.path.exists(os.path.join(fake, "childpid")) and os.path.getsize(os.path.join(fake, "childpid")) > 0: break
    time.sleep(0.1)
time.sleep(0.3)
p.send_signal(signal.SIGINT)
try: print(p.wait(timeout=20))
except subprocess.TimeoutExpired:
    p.kill(); print("timeout")
PYEOF
)"
  check "ac3b_${mode}_int_rc" 130 "$irc"; check "ac3b_${mode}_int_lock" 0 "$(nlock)"
  sleep 0.3
  if alive "$(cat "$FAKE/childpid")"; then bad "ac3b_${mode}_int_child_gone"; else pass "ac3b_${mode}_int_child_gone"; fi
  if [ -s "$FAKE/gpid" ]; then if alive "$(cat "$FAKE/gpid")"; then bad "ac3b_${mode}_int_grandchild_gone"; else pass "ac3b_${mode}_int_grandchild_gone"; fi; fi
  reap_fake
done

echo "# AC4 codex 대체"
newenv PASS; run "$MC" CODEX_DISABLE=1 --
check ac4_disable_rc 0 "$RC"
has ac4_disable_qa "claude kind=qa agent=qa model=sonnet" "$(calls | sed -n 2p)"
has ac4_disable_log "qa-claude" "$(cat "$WD/cycle.log")"
hasnt ac4_codex_not_called "codex kind" "$(calls)"
newenv PASS; echo 1 > "$FAKE/codex_login_rc"; run "$MC" --
has ac4_login_qa "claude kind=qa agent=qa" "$(calls | sed -n 2p)"
has ac4_login_log "qa-claude" "$(cat "$WD/cycle.log")"
newenv PASS; run "$MN" CODEX_DISABLE=1 --
check ac4_nofallback_rc 4 "$RC"; has ac4_nofallback_last "DEV_ESCALATION" "$LAST"; has ac4_nofallback_warn "qa-claude" "$ERR"
newenv PASS; run "$MX" CODEX_DISABLE=1 --
has ac4_dev_fallback "claude kind=dev agent=dev model=sonnet" "$(calls | sed -n 1p)"

echo "# AC6 스크립트 검사"
if bash "$ROOT/team/scripts/check-scripts.sh" "$RUNCYCLE" "$ROOT/team/scripts/_members.sh"; then pass ac6_check_scripts; else bad ac6_check_scripts; fi
if bash -n "$RUNCYCLE"; then pass ac6_syntax; else bad ac6_syntax; fi

if [ "$fail" = 0 ]; then echo "전부 통과"; else echo "실패 있음"; exit 1; fi
