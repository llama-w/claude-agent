#!/usr/bin/env bash
# 지금 PC의 팀 설정(~/.claude)을 이 키트 폴더로 다시 담는다. 역할·스크립트를 고친 뒤 실행.
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"; SRC="${CLAUDE_HOME:-$HOME/.claude}"
mkdir -p "$KIT/agents" "$KIT/team/scripts"
PY="$(command -v python3 || command -v python)"
cp "$SRC"/agents/{lead,planner,developer,tester,librarian}.md "$KIT/agents/"
cp "$SRC/team/members.md" "$SRC/team/CHANGELOG.md" "$KIT/team/"
cp "$SRC"/team/scripts/*.sh "$SRC"/team/scripts/*.py "$KIT/team/scripts/" 2>/dev/null || cp "$SRC"/team/scripts/*.sh "$KIT/team/scripts/"
# 스킬: 저장소에 이미 있는 스킬만 같은 분류 폴더로 되돌려 담는다 (새 스킬은 분류 폴더를 정해 손으로 한 번 넣는다)
if [ -d "$KIT/skills" ]; then
  for d in "$KIT"/skills/*/*/; do
    name="$(basename "$d")"; [ -f "$SRC/skills/$name/SKILL.md" ] && cp -r "$SRC/skills/$name/." "$d"
  done
fi
# 줄바꿈은 LF 로 (Windows 에서 CRLF 로 바뀐 파일 대비, macOS bash 가 CRLF 스크립트를 못 읽음)
"$PY" - "$KIT" <<'PYEOF'
import sys, pathlib
root = pathlib.Path(sys.argv[1])
for sub in ("agents", "team", "skills"):
    for p in (root / sub).rglob("*"):
        if p.suffix in (".md", ".sh", ".py") and p.is_file():
            b = p.read_bytes()
            if bytes([13, 10]) in b: p.write_bytes(b.replace(bytes([13, 10]), bytes([10])))
PYEOF
"$PY" - "$SRC/CLAUDE.md" "$KIT/claude-md-team-block.md" <<'PYEOF'
import sys, re
s = open(sys.argv[1], encoding='utf-8').read()
m = re.search(r"<!-- agent-team:start -->\n(.*?)\n<!-- agent-team:end -->", s, flags=re.S) \
    or re.search(r"^(# AI 에이전트 팀 운영 방식\n.*?)(?=^# |\Z)", s, flags=re.S | re.M)
if not m: sys.exit("CLAUDE.md 에 팀 블록이 없습니다")
open(sys.argv[2], 'w', encoding='utf-8').write(m.group(1).strip() + "\n")
PYEOF
echo "키트 갱신: $KIT ($(date '+%F %T'))"
