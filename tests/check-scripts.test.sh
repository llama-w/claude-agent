#!/usr/bin/env bash
# check-scripts.sh 단위 테스트 (AC1~AC4, AC6). 사용: bash tests/check-scripts.test.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CHECK="$ROOT/team/scripts/check-scripts.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fail=0
pass() { echo "  ok   $*"; }
bad() { echo "  FAIL $*"; fail=1; }

# expect <이름> <기대 exit> <파일 내용>
expect() {
  local name="$1" want="$2" body="$3" f="$TMP/$1.sh" out rc
  printf '%s\n' "#!/usr/bin/env bash" "$body" > "$f"
  set +e; out="$(bash "$CHECK" "$f" 2>&1)"; rc=$?; set -e
  if [ "$rc" != "$want" ]; then bad "$name: exit $rc (기대 $want) $out"; return; fi
  if [ "$want" = 1 ] && ! printf '%s' "$out" | grep -q "$f:2:"; then bad "$name: 출력에 파일:줄 없음: $out"; return; fi
  if [ "$want" = 0 ] && [ -n "$out" ]; then bad "$name: 통과인데 출력 있음: $out"; return; fi
  pass "$name"
}

expect ac1_var_hangul 1 'echo "$round회차"'
expect ac2_braced     0 'echo "${round}회차"'
expect ac3_comment    0 '  # $round회차'
expect ac4_ascii      0 'echo "$round round"'
expect positional     0 'echo "$1회차 $?개"'

# AC6: install.sh 는 검사 실패 시 설치 전에 종료 (DRY_RUN=1)
KIT="$TMP/kit"; mkdir -p "$KIT/team/scripts"
cp "$ROOT/install.sh" "$KIT/"; cp "$CHECK" "$KIT/team/scripts/"
printf '%s\n' '#!/usr/bin/env bash' 'echo "$round회차"' > "$KIT/team/scripts/broken.sh"
set +e; out="$(DRY_RUN=1 CLAUDE_HOME="$TMP/home" bash "$KIT/install.sh" 2>&1)"; rc=$?; set -e
if [ "$rc" != 0 ] && ! printf '%s' "$out" | grep -q '^2) 팀 파일 설치' && printf '%s' "$out" | grep -q 'broken.sh:2:'; then
  pass "ac6_install_stops"
else bad "ac6_install_stops: exit $rc $out"; fi
set +e; out="$(SKIP_CHECK=1 DRY_RUN=1 CLAUDE_HOME="$TMP/home" bash "$KIT/install.sh" 2>&1)"; set -e
if printf '%s' "$out" | grep -q '^2) 팀 파일 설치'; then pass "skip_check"; else bad "skip_check: $out"; fi

[ "$fail" = 0 ] && echo "전부 통과" || { echo "실패 있음"; exit 1; }
