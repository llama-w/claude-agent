#!/usr/bin/env bash
# AI 에이전트 팀(팀장·개발자·QA) 한 번에 설치.
# 사용: bash install.sh            (Git Bash / WSL / macOS / Linux)
#       DRY_RUN=1 bash install.sh   (무엇을 할지만 출력)
# 하는 일
#   1) 필요 도구 확인 (claude, herdr, python, git, codex)
#   2) ~/.claude/agents/{chief,dev,qa,librarian}.md, ~/.claude/team/ 설치 (바뀌는 기존 파일만 백업,
#      backup-team-* 는 최근 KEEP_BACKUPS(기본 5)개만 남김)
#   2-1) skills/<분류>/<이름>/ → ~/.claude/skills/<이름>/ 설치 (분류 폴더는 저장소 정리용, 설치할 때는 펼친다)
#   3) ~/.claude/CLAUDE.md 에 「AI 에이전트 팀 운영 방식」 블록 넣기/교체 (표시 줄 사이만 바꿈)
#   4) herdr 가 있으면 Claude Code 연동(herdr integration install claude)
# 못 하는 일: herdr·Claude Code 설치와 로그인, 프로젝트별 규칙(각 저장소 CLAUDE.md)
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
DEST="${CLAUDE_HOME:-$HOME/.claude}"
case "${KEEP_BACKUPS:-5}" in
  ''|*[!0-9]*) kb_bad=1 ;;
  *) [ "$((10#${KEEP_BACKUPS:-5}))" -ge 1 ] || kb_bad=1 ;;
esac
case "${kb_bad:-}" in
  1) echo "  ✖ KEEP_BACKUPS 는 양의 정수여야 한다 (받은 값: ${KEEP_BACKUPS:-}). 아무것도 설치·삭제하지 않았다." >&2; exit 1 ;;
esac
TS="$(date +%Y%m%d-%H%M%S)"; BAK="$DEST/backup-team-$TS"
run() { if [ -n "${DRY_RUN:-}" ]; then echo "[dry] $*"; else "$@"; fi; }
ok() { echo "  ✔ $*"; }; warn() { echo "  ! $*"; }

echo "1) 도구 확인"
command -v claude >/dev/null && ok "claude" || warn "claude 없음 → https://docs.claude.com/claude-code 설치 후 로그인"
H="${HERDR_BIN_PATH:-$(command -v herdr || true)}"
[ -n "$H" ] && ok "herdr ($H)" || warn "herdr 없음 → Windows: powershell -ExecutionPolicy Bypass -c \"irm https://herdr.dev/install.ps1 | iex\" / macOS·Linux: curl -fsSL https://herdr.dev/install.sh | sh"
{ command -v python3 || command -v python; } >/dev/null && ok "python" || warn "python 없음 (스크립트가 herdr JSON 을 python 으로 읽음)"
command -v git >/dev/null && ok "git" || warn "git 없음"
command -v codex >/dev/null && ok "codex" || warn "codex 없음 (members.md 에서 CLI 가 codex 인 역할, 기본 qa) → npm install -g @openai/codex 후 codex login"

cd "$KIT"
# 스크립트 회귀 검사 ($변수 뒤 한글). 실패하면 아무것도 설치하지 않는다. SKIP_CHECK=1 이면 건너뜀.
if [ -z "${SKIP_CHECK:-}" ]; then
  bash "$KIT/team/scripts/check-scripts.sh" || { warn "스크립트 검사 실패 → \$변수 뒤 한글은 \${변수} 로 고친 뒤 다시 실행 (건너뛰기: SKIP_CHECK=1)"; exit 1; }
  ok "스크립트 검사"
fi
# CLAUDE.md 팀 블록(3)은 python 으로 고친다. 없으면 파일을 하나도 바꾸기 전에 멈춘다 (반쯤 설치된 상태를 남기지 않음).
PY="$(command -v python3 || command -v python || true)"
if [ -z "$PY" ]; then
  if [ -n "${DRY_RUN:-}" ]; then echo "[dry] python 없음 → 실제 실행이면 여기서 멈춤"
  else warn "python 없음 → 설치한 뒤 다시 실행 (아무것도 설치하지 않았다)"; exit 1; fi
fi
echo "2) 팀 파일 설치 → $DEST (기존 것은 $BAK 로 백업)"
run mkdir -p "$DEST/agents" "$DEST/team/scripts"
for f in agents/chief.md agents/dev.md agents/qa.md agents/librarian.md team/members.md team/CHANGELOG.md team/scripts/*.sh team/scripts/*.py; do
  rel="${f#$KIT/}"; src="$KIT/$rel"; dst="$DEST/$rel"
  if [ -f "$dst" ] && ! cmp -s "$src" "$dst"; then run mkdir -p "$BAK/$(dirname "$rel")"; run cp "$dst" "$BAK/$rel"; fi
  run cp "$src" "$dst"
done
run chmod +x "$DEST/team/scripts/"*.sh
ok "agents 4개, team/members.md, team/scripts"

if [ -d "$KIT/skills" ]; then
  n=0
  for d in "$KIT"/skills/*/*/; do
    [ -f "$d/SKILL.md" ] || continue
    name="$(basename "$d")"; dst="$DEST/skills/$name"
    if [ -d "$dst" ] && ! diff -rq "$d" "$dst" >/dev/null 2>&1; then run mkdir -p "$BAK/skills"; run cp -r "$dst" "$BAK/skills/"; fi
    run mkdir -p "$dst"; run cp -r "$d". "$dst/"; n=$((n+1))
  done
  ok "skills ${n}개"
fi

# 예전 에이전트·스킬 정리: v1(llama-*)과 v1 스킬은 규약 스킬의 references/ 로 들어갔고, v2 이름(lead/developer/tester)은 v3.0 에서 바뀌었고, planner 는 v3.2 에서 없앴다(팀장이 스펙을 쓴다). 남아 있으면 따로 자동 호출되어 규약과 부딪치므로 백업 후 지운다.
LEGACY_AGENTS="planner lead developer tester llama-ja-designer llama-ja-dev llama-ja-qa llama-ja-reviewer llama-py-designer llama-py-dev llama-py-qa llama-py-reviewer"
LEGACY_SKILLS="api-design db-design error-handling layered-architecture controller-pattern dto-conversion repository-pattern python-fastapi-router python-pydantic-schema python-sqlalchemy-async python-exception-handling"
m=0
for a in $LEGACY_AGENTS; do
  f="$DEST/agents/$a.md"; [ -f "$f" ] || continue
  run mkdir -p "$BAK/agents"; run mv "$f" "$BAK/agents/"; m=$((m+1))
done
for s in $LEGACY_SKILLS; do
  d="$DEST/skills/$s"; [ -d "$d" ] || continue
  run mkdir -p "$BAK/skills-legacy"; run mv "$d" "$BAK/skills-legacy/"; m=$((m+1))
done
[ "$m" -gt 0 ] && ok "예전 에이전트·스킬 ${m}개를 $BAK 로 옮김" || ok "예전 에이전트·스킬 없음"

echo "3) ~/.claude/CLAUDE.md 팀 블록"
CM="$DEST/CLAUDE.md"; B="<!-- agent-team:start -->"; E="<!-- agent-team:end -->"
if [ -z "${DRY_RUN:-}" ]; then
  touch "$CM"; NEWCM="$(mktemp)"
  "$PY" - "$CM" "$KIT/claude-md-team-block.md" "$B" "$E" "$NEWCM" <<'PYEOF'
import sys, re
cm, blk, b, e, out = sys.argv[1:6]
s = open(cm, encoding='utf-8').read(); block = open(blk, encoding='utf-8').read().strip()
new = f"{b}\n{block}\n{e}"
if b in s and e in s:
    s = re.sub(re.escape(b) + r".*?" + re.escape(e), lambda m: new, s, flags=re.S)
else:
    # 표시 줄 없이 같은 제목 블록이 이미 있으면 그 블록을 교체, 없으면 끝에 추가
    m = re.search(r"^# AI 에이전트 팀 운영 방식\n.*?(?=^# |\Z)", s, flags=re.S | re.M)
    s = (s[:m.start()] + new + "\n\n" + s[m.end():]) if m else (s.rstrip() + "\n\n" + new + "\n")
open(out, 'w', encoding='utf-8').write(s)
PYEOF
  # 내용이 바뀔 때만 백업하고 덮어쓴다 (바뀐 파일이 없으면 백업 폴더를 만들지 않는다)
  if cmp -s "$NEWCM" "$CM"; then rm -f "$NEWCM"; ok "팀 블록 그대로"
  else [ -s "$CM" ] && { mkdir -p "$BAK"; cp "$CM" "$BAK/CLAUDE.md"; }; cat "$NEWCM" > "$CM"; rm -f "$NEWCM"; ok "팀 블록 반영"; fi
else echo "[dry] $CM 에 팀 블록 넣기/교체"; fi

# 백업은 최근 KEEP_BACKUPS(기본 5)개만 남긴다. 폴더 이름(시각)순 = 오래된 순.
KEEP="${KEEP_BACKUPS:-5}"
baks="$(ls -d "$DEST"/backup-team-* 2>/dev/null | sort || true)"
nb="$(printf '%s' "$baks" | grep -c . || true)"
if [ "$nb" -gt "$KEEP" ]; then
  printf '%s\n' "$baks" | head -n "$((nb-KEEP))" | while IFS= read -r d; do run rm -rf "$d"; done
  ok "오래된 백업 $((nb-KEEP))개 정리 (최근 ${KEEP}개 남김)"
fi

echo "4) herdr ↔ Claude Code 연동"
if [ -n "$H" ]; then run "$H" integration install claude && ok "integration 설치" || warn "integration 실패 — 수동: herdr integration install claude"; else warn "herdr 설치 후 다시 실행"; fi

cat <<'TXT'

완료. 다음 순서로 시작:
  1) 프로젝트 폴더에서 herdr 실행 → 첫 패널에서 claude (팀장, /model opus)
  2) 팀장에게: bash ~/.claude/team/scripts/spawn.sh   (개발자·QA 패널 생성)
  3) 프로젝트 규칙(지정 문서, 커밋·push 규칙 등)은 그 저장소 CLAUDE.md 에 적는다
TXT
