#!/usr/bin/env bash
# _lock.sh 단위 테스트 (스펙 .team/specs/setup.md AC8). 실제 ~/.claude 는 쓰지 않는다 (CLAUDE_HOME=임시).
# 사용: bash tests/lock.test.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
LOCK="$ROOT/team/scripts/_lock.sh"
fail=0
pass() { echo "  ok   $*"; }
bad() { echo "  FAIL $*"; fail=1; }
RUN="$TMP/home/team/run"
nlock() { ls "$RUN"/*.pid 2>/dev/null | wc -l | tr -d ' '; }
# child <본문> : lock_acquire 를 부른 하위 셸을 돌린다
child() { set +e; CLAUDE_HOME="$TMP/home" bash -c ". '$LOCK'; lock_acquire cycle-proj; [ -f '$RUN/cycle-proj.pid' ] || exit 9; $1" ; rc=$?; set -e; }

child 'true'
if [ "$rc" = 0 ] && [ "$(nlock)" = 0 ]; then pass "ac8_normal_exit"; else bad "ac8_normal_exit rc=$rc n=$(nlock)"; fi
child 'exit 1'
if [ "$rc" = 1 ] && [ "$(nlock)" = 0 ]; then pass "ac8_exit_1"; else bad "ac8_exit_1 rc=$rc n=$(nlock)"; fi
child 'kill -TERM $$'
if [ "$rc" != 0 ] && [ "$(nlock)" = 0 ]; then pass "ac8_kill_term"; else bad "ac8_kill_term rc=$rc n=$(nlock)"; fi
child 'kill -INT $$'
if [ "$rc" != 0 ] && [ "$(nlock)" = 0 ]; then pass "ac8_kill_int"; else bad "ac8_kill_int rc=$rc n=$(nlock)"; fi

# 잠금 파일에는 PID 한 줄
CLAUDE_HOME="$TMP/home" bash -c ". '$LOCK'; lock_acquire a-b; cat '$RUN/a-b.pid' > '$TMP/pid.txt'; echo \$\$ > '$TMP/me.txt'"
if [ "$(cat "$TMP/pid.txt")" = "$(cat "$TMP/me.txt")" ]; then pass "lock_file_has_pid"; else bad "lock_file_has_pid"; fi

# lock_alive: 살아 있는 PID 만 출력, 죽은 PID 파일은 지움
sleep 300 & LIVE=$!
sleep 0 & DEAD=$!; wait "$DEAD" 2>/dev/null || true
mkdir -p "$RUN"; echo "$LIVE" > "$RUN/live-x.pid"; echo "$DEAD" > "$RUN/dead-x.pid"
alive="$(CLAUDE_HOME="$TMP/home" bash -c ". '$LOCK'; lock_alive")"
if printf '%s\n' "$alive" | grep -q 'live-x.pid' && ! printf '%s' "$alive" | grep -q 'dead-x' && [ ! -e "$RUN/dead-x.pid" ] && [ -e "$RUN/live-x.pid" ]; then
  pass "lock_alive_lists_live_removes_dead"; else bad "lock_alive_lists_live_removes_dead: [$alive]"; fi
kill "$LIVE" 2>/dev/null || true; wait "$LIVE" 2>/dev/null || true
rm -f "$RUN"/*.pid
# 폴더가 없어도 오류 없이 빈 출력
if [ -z "$(CLAUDE_HOME="$TMP/none" bash -c ". '$LOCK'; lock_alive")" ]; then pass "lock_alive_no_dir"; else bad "lock_alive_no_dir"; fi

[ "$fail" = 0 ] && echo "전부 통과" || { echo "실패 있음"; exit 1; }
