#!/usr/bin/env bash
# 저장소 정리 단위 테스트 (스펙 .team/specs/repo-cleanup.md AC1~AC3).
# 사용: bash tests/repo-cleanup.test.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
pass() { echo "  ok   $*"; }
bad() { echo "  FAIL $*"; fail=1; }
cd "$ROOT"

# AC1: 캐시 산출물을 추적하지 않고, ignore 규칙이 있다
if [ -z "$(git ls-files | grep -E '(^|/)__pycache__/|\.pyc$' || true)" ]; then pass "ac1_no_tracked_cache"; else bad "ac1_no_tracked_cache"; fi
[ ! -e team/scripts/__pycache__ ] && pass "ac1_no_cache_dir" || bad "ac1_no_cache_dir"
if git check-ignore -q team/scripts/__pycache__/x.pyc && git check-ignore -q a/b.pyc; then pass "ac1_ignore_rules"; else bad "ac1_ignore_rules"; fi
if grep -qx '.idea' .gitignore && grep -qx '.DS_Store' .gitignore; then pass "ac1_old_ignore_kept"; else bad "ac1_old_ignore_kept"; fi

# AC2: 두 스크립트가 없고 README 목록에도 없다
for s in dispatch relayout; do
  [ ! -e "team/scripts/$s.sh" ] && pass "ac2_no_$s" || bad "ac2_no_$s"
  if grep -rq "$s\.sh" README.md team/scripts agents skills 2>/dev/null; then bad "ac2_no_ref_$s"; else pass "ac2_no_ref_$s"; fi
done

# AC3: CHANGELOG 최상단 항목에 제거 이유가 있다
top="$(awk '/^## /{n++} n==1' team/CHANGELOG.md)"
if echo "$top" | grep -q 'dispatch.sh' && echo "$top" | grep -q 'relayout.sh' && echo "$top" | grep -q '이유'; then pass "ac3_changelog_top"; else bad "ac3_changelog_top"; fi

exit $fail
