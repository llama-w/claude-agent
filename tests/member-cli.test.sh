#!/usr/bin/env bash
# 팀원 CLI(claude / codex) 선택 단위 테스트 (스펙 .team/specs/member-cli.md AC1~AC4, AC8).
# herdr 는 가짜 스크립트(H)로 바꿔 보낸 명령을 기록한다. 사용: bash tests/member-cli.test.sh
set -euo pipefail
# 부모 순환이 넘긴 제어 환경변수를 상속하지 않는다 (케이스가 필요한 값만 직접 준다)
unset BASE SKIP_DEV CODEX_DISABLE DEV_ROLE TEST_ROLE ESCALATE_AFTER ESCALATE_MODEL HANDOFF_ROLE IDLE_GRACE KILL_GRACE MEMBERS POLL SETTLE STEP_TIMEOUT
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPTS="$ROOT/team/scripts"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fail=0
pass() { echo "  ok   $*"; }
bad() { echo "  FAIL $*"; fail=1; }
# check <이름> <기대> <실제>
check() { if [ "$2" = "$3" ]; then pass "$1"; else bad "$1: 기대 [$2] 실제 [$3]"; fi; }

# 임시 members.md: dev 는 codex, qa 는 codex+effort, dev-claude 는 claude. 볼트 표의 행은 읽으면 안 된다.
write_members() {  # write_members <파일> <dev CLI> <dev 모델>
  cat > "$1" <<EOF
# 팀원 구성

## 구성

| 역할 | CLI | 모델 | effort | 탭 | 비고 |
|---|---|---|---|---|---|
| chief | claude | opus | | team-leader | 메인 |
| dev | $2 | $3 | | dev-team | |
| qa | codex | gpt-5.6-sol | low | dev-team | |
| dev-claude | claude | sonnet | | dev-team | |
| qa-claude | claude | sonnet | high | dev-team | |

## 볼트

| 역할 | CLI | 모델 | 워크스페이스 | 비고 |
|---|---|---|---|---|
| librarian | codex | opus | memo | |
EOF
}
M="$TMP/members.md"; write_members "$M" codex gpt-5.6-sol

# 가짜 herdr: 모든 호출을 h.log 에 남긴다. agent list 는 agents.json, workspace list 는 w1=ws.
# SIM_DIR 이 있으면 prompt 안의 리포트 경로에 판정 줄을 써서 개발자·QA 를 흉내 낸다 (QA 는 항상 FAIL).
cat > "$TMP/H" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE_DIR/h.log"
case "$1 $2" in
  "workspace list") echo '{"result":{"workspaces":[{"workspace_id":"w1","label":"ws"}]}}' ;;
  "agent list") cat "$FAKE_DIR/agents.json" ;;
  "agent prompt")
    if [ -n "${SIM_DIR:-}" ]; then
      # 파일 mtime 이 cycle.sh 의 이전 값보다 커지도록 호출마다 미래로 민다
      n=$(( $(cat "$FAKE_DIR/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$FAKE_DIR/n"
      # QA 프롬프트에는 'VERDICT:' 규칙이 있고, 개발자 프롬프트에는 없다 (둘 다 다른 쪽 파일 경로를 담는다)
      case "$4" in
        *"VERDICT:"*) f="$(printf '%s' "$4" | grep -oE "$SIM_DIR/test-round-[0-9]+\.md" | tail -1)" ;;
        *) f="$(printf '%s' "$4" | grep -oE "$SIM_DIR/dev-report\.md" | head -1)" ;;
      esac
      case "$f" in
        */dev-report.md) echo "STATUS: DONE" >> "$f" ;;
        */test-round-*) echo "VERDICT: FAIL" > "$f" ;;
      esac
      [ -n "$f" ] && python3 -c 'import os,sys,time;t=time.time()+10*int(sys.argv[2]);os.utime(sys.argv[1],(t,t))' "$f" "$n"
    fi ;;
  *) echo '{}' ;;
esac
EOF
chmod +x "$TMP/H"
cat > "$TMP/agents.json" <<'EOF'
{"result":{"agents":[
 {"workspace_id":"w1","name":"ws-dev","pane_id":"p-dev","agent_status":"idle"},
 {"workspace_id":"w1","name":"ws-qa","pane_id":"p-qa","agent_status":"idle"},
 {"workspace_id":"w1","name":"ws-dev-claude","pane_id":"p-dc","agent_status":"idle"},
 {"workspace_id":"w1","name":"ws-qa-claude","pane_id":"p-qc","agent_status":"idle"}]}}
EOF
# cycle.sh 가 커밋 범위(BASE..HEAD)를 쓰도록 임시 폴더를 git 저장소로
git init -q "$TMP" && git -C "$TMP" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
export FAKE_DIR="$TMP" HERDR_BIN_PATH="$TMP/H" HERDR_WORKSPACE_ID=w1 MEMBERS="$M"

# 하위 셸에서 _herdr.sh 를 읽고 명령 실행
in_herdr() { bash -c '. "$1/_herdr.sh"; shift; eval "$*"' _ "$SCRIPTS" "$@"; }

echo "AC1 member_field"
check ac1_cli_codex   codex        "$(in_herdr member_field qa cli)"
check ac1_model       gpt-5.6-sol  "$(in_herdr member_field qa model)"
check ac1_effort      low          "$(in_herdr member_field qa effort)"
check ac1_tab         dev-team     "$(in_herdr member_field qa tab)"
check ac1_effort_empty ""          "$(in_herdr member_field dev-claude effort)"
check ac1_tab_after_empty dev-team "$(in_herdr member_field dev-claude tab)"
check ac1_unknown_cli claude       "$(in_herdr member_field nobody cli)"
check ac1_unknown_model ""         "$(in_herdr member_field nobody model)"
check ac1_vault_ignored claude     "$(in_herdr member_field librarian cli)"

echo "AC2 launch_args"
check ac2_codex  "-m gpt-5.6-sol -c model_reasoning_effort=low --ask-for-approval never --sandbox danger-full-access" "$(in_herdr 'launch_args qa codex gpt-5.6-sol low; echo "${ARGS[*]}"')"
case "$(in_herdr 'launch_args dev codex gpt-5.6-sol low; echo "${ARGS[*]}"')" in
  *--ask-for-approval*|*--sandbox*) bad "ac2_codex_dev_no_approval_flags" ;;
  *) pass ac2_codex_dev_no_approval_flags ;;
esac
check ac2_codex_no_effort "-m gpt-5.6-sol" "$(in_herdr 'launch_args dev codex gpt-5.6-sol ""; echo "${ARGS[*]}"')"
check ac2_claude "--agent dev --model sonnet" "$(in_herdr 'launch_args dev-claude claude sonnet ""; echo "${ARGS[*]}"')"
check ac2_claude_effort "--agent qa --model sonnet --effort high" "$(in_herdr 'launch_args qa-claude claude sonnet high; echo "${ARGS[*]}"')"
check ac2_suffix_base "--agent qa --model sonnet" "$(in_herdr 'launch_args qa-b claude sonnet ""; echo "${ARGS[*]}"')"

echo "AC3 reset_agent"
: > "$TMP/h.log"; in_herdr reset_agent qa 2>/dev/null
prompts="$(grep '^agent prompt p-qa' "$TMP/h.log" || true)"
check ac3_codex_clear "agent prompt p-qa /new" "$(printf '%s\n' "$prompts" | sed -n 1p)"
case "$(printf '%s\n' "$prompts" | sed -n 2p)" in
  *"~/.claude/agents/qa.md"*) pass ac3_codex_role_prompt ;;
  *) bad "ac3_codex_role_prompt: $prompts" ;;
esac
grep -q '^agent rename p-qa ws-qa' "$TMP/h.log" && pass ac3_codex_rename || bad "ac3_codex_rename"
: > "$TMP/h.log"; in_herdr reset_agent dev-claude 2>/dev/null
check ac3_claude_only_clear "agent prompt p-dc /clear" "$(grep '^agent prompt' "$TMP/h.log" || true)"

# cycle.sh 를 가짜 herdr 로 끝까지 돌린다 (QA 는 매번 FAIL)
run_cycle() {  # run_cycle <이름> [최대 수정 횟수]
  local d="$TMP/$1"; mkdir -p "$d"; echo "# brief" > "$d/brief.md"; : > "$TMP/h.log"; rm -f "$TMP/n"
  set +e
  ( cd "$TMP" && SIM_DIR="$d" POLL=0 SETTLE=0 IDLE_GRACE=3 STEP_TIMEOUT=60 bash "$SCRIPTS/cycle.sh" "$d/spec.md" "$d/brief.md" "$d" ${2:-} >"$d/out" 2>"$d/err" )
  RC=$?; set -e
}

echo "AC8 dev=codex 사다리"
run_cycle codex
check ac8_exit_max_rounds 2 "$RC"
check ac8_default_max_4 "MAX_ROUNDS $TMP/codex/test-round-5.md" "$(cat "$TMP/codex/out")"
# 수정 프롬프트(수정 N회차)가 간 패널 순서: 1회차 codex dev, 2회차부터 dev-claude
fixes="$(grep -E '^agent prompt p-[a-z]+ .*수정 [0-9]+회차: ' "$TMP/h.log" | awk '{print $3}' | tr '\n' ' ' || true)"
check ac8_fix_targets "p-dev p-dc p-dc p-dc " "$fixes"
handoff="$(grep -E '^agent prompt p-dc .*수정 2회차' "$TMP/h.log" || true)"
for want in "$TMP/codex/brief.md" "$TMP/codex/test-round-2.md" "..HEAD" "$TMP/codex/dev-report.md"; do
  case "$handoff" in *"$want"*) pass "ac8_handoff_has $want" ;; *) bad "ac8_handoff_has $want: $handoff" ;; esac
done
# /model opus 는 FAIL 3회 뒤(수정 3회차 전) dev-claude 패널에만, codex dev 패널에는 /model 을 보내지 않는다
order="$(grep -E '^agent prompt p-dc ' "$TMP/h.log" | grep -oE '/model opus|수정 [23]회차' | tr '\n' ' ' || true)"
check ac8_opus_after_handoff_fail "수정 2회차 /model opus 수정 3회차 " "$order"
check ac8_no_model_to_codex "" "$(grep -E '^agent prompt p-dev /model' "$TMP/h.log" || true)"
grep -qE '^agent prompt p-dc /model sonnet' "$TMP/h.log" && pass ac8_restore_model || bad ac8_restore_model
grep -qE '^agent prompt p-dc /clear' "$TMP/h.log" && pass ac8_reset_handoff_pane || bad ac8_reset_handoff_pane
grep -qE '^agent prompt p-dev /new' "$TMP/h.log" && pass ac8_reset_codex_dev || bad ac8_reset_codex_dev

run_cycle codex-max 1
check ac8_max_arg_wins "MAX_ROUNDS $TMP/codex-max/test-round-2.md" "$(cat "$TMP/codex-max/out")"

echo "AC4 dev=claude 는 지금과 같다"
write_members "$M" claude sonnet
run_cycle claude
check ac4_default_max_3 "MAX_ROUNDS $TMP/claude/test-round-4.md" "$(cat "$TMP/claude/out")"
check ac4_no_handoff "" "$(grep -E '^agent prompt p-dc .*수정' "$TMP/h.log" || true)"
grep -qE '^agent prompt p-dev /model opus' "$TMP/h.log" && pass ac4_claude_opus || bad ac4_claude_opus
write_members "$M" codex gpt-5.6-sol
run_cycle codex-nomodel
check ac4_codex_no_model_to_dev "" "$(grep -E '^agent prompt p-dev /model' "$TMP/h.log" || true)"

[ "$fail" = 0 ] && echo "전부 통과" || { echo "실패 있음"; exit 1; }
