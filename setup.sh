#!/usr/bin/env bash
# 명령 하나로 설치·업데이트 (macOS / Linux / Git Bash). Windows PowerShell 은 setup.ps1 이 이 파일을 부른다.
# 사용: bash setup.sh [--no-pull] [--yes] [--dry-run]
#   --no-pull  git pull 을 건너뛴다 (커밋 안 된 변경이 있어도 계속)
#   --yes      없는 도구를 묻지 않고 설치한다 (기본은 묻고, 답이 없으면 N)
#   --dry-run  pull·설치·도구 설치를 하지 않고 할 일만 출력 (= DRY_RUN=1)
# 하는 일: 저장소 pull → 스크립트 검사 → 실행 중인 cycle.sh/ask.sh 확인 → 도구 확인(git, python, claude, herdr, codex)
#          → install.sh → 로그인 상태 → 요약 표
# 테스트용: SETUP_PROC_LIST 가 있으면 프로세스 목록 대신 그 내용을 쓴다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
ORIG_ARGS=("$@")
NO_PULL=""; YES=""; DRY="${DRY_RUN:-}"
for a in "$@"; do
  case "$a" in
    --no-pull) NO_PULL=1 ;;
    --yes|-y) YES=1 ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) echo "모르는 옵션: $a (사용: bash setup.sh [--no-pull] [--yes] [--dry-run])" >&2; exit 2 ;;
  esac
done
ok() { echo "  ✔ $*"; }; warn() { echo "  ! $*"; }; die() { echo "  ✖ $*" >&2; exit 1; }

# 도구 확인 (5 단계). git 이 없으면 저장소 확인 전에 먼저 돈다.
OS="$(uname -s)"
PM=""; command -v brew >/dev/null 2>&1 && PM=brew
[ -z "$PM" ] && { command -v winget >/dev/null 2>&1 || command -v winget.exe >/dev/null 2>&1; } && PM=winget
has() {
  case "$1" in
    python) command -v python3 >/dev/null 2>&1 || command -v python >/dev/null 2>&1 ;;
    herdr) [ -n "${HERDR_BIN_PATH:-}" ] && [ -x "$HERDR_BIN_PATH" ] || command -v herdr >/dev/null 2>&1 ;;
    *) command -v "$1" >/dev/null 2>&1 ;;
  esac
}
install_cmd() {  # 설치 수단으로 깔 명령 (없으면 빈 줄)
  case "$PM:$1" in
    brew:git) echo "brew install git" ;;
    brew:python) echo "brew install python" ;;
    brew:claude) echo "brew install --cask claude-code" ;;
    brew:codex) echo "brew install --cask codex" ;;
    winget:git) echo "winget install --id Git.Git -e" ;;
    winget:python) echo "winget install --id Python.Python.3.12 -e" ;;
    winget:claude) echo "winget install --id Anthropic.ClaudeCode -e" ;;
    *) echo "" ;;
  esac
}
guide() {  # 직접 설치 안내
  case "$1" in
    git) echo "https://git-scm.com/downloads" ;;
    python) echo "https://www.python.org/downloads/" ;;
    claude) echo "https://docs.claude.com/claude-code (curl -fsSL https://claude.ai/install.sh | bash)" ;;
    herdr) case "$OS" in MINGW*|MSYS*|CYGWIN*) echo "powershell -ExecutionPolicy Bypass -c \"irm https://herdr.dev/install.ps1 | iex\"" ;;
                         *) echo "curl -fsSL https://herdr.dev/install.sh | sh" ;; esac ;;
    codex) echo "npm install -g @openai/codex" ;;
  esac
}
TOOLS="git python claude herdr codex"
check_tool() {  # check_tool <도구> : 있으면 ✔, 없으면 설치 명령을 묻거나(--yes 면 설치) 안내
  local t="$1" cmd ans
  if has "$t"; then ok "$t"; return; fi
  cmd="$(install_cmd "$t")"
  if [ -z "$cmd" ]; then warn "$t 없음 → 직접 설치: $(guide "$t")"; return; fi
  if [ -n "$DRY" ]; then echo "  [dry] $t 없음 → $cmd"; return; fi
  ans=n
  if [ -n "$YES" ]; then ans=y
  else
    printf '  ? %s 없음. 설치할까요: %s [y/N] ' "$t" "$cmd"
    read -r ans || ans=n; echo
  fi
  case "$ans" in
    y|Y|yes|YES)
      if $cmd; then has "$t" && ok "$t 설치됨" || warn "$t 설치 명령은 끝났지만 PATH 에 없다 → 새 터미널에서 다시 실행"
      else warn "$t 설치 실패 → 직접 설치: $(guide "$t")"; fi ;;
    *) warn "$t 설치 안 함 → 나중에: $cmd (또는 $(guide "$t"))" ;;
  esac
}

# 1) 저장소. git 이 없으면 git 만 먼저 확인(설치 안내·설치)하고, 그래도 없으면 멈춘다 (dry-run 은 저장소 단계만 건너뜀).
#    다른 도구는 저장소 확인·사전 검사(2~4)를 통과한 뒤 5) 에서 본다.
cd "$ROOT"
echo "1) 저장소 $ROOT"
NO_GIT=""
if ! has git; then
  check_tool git
  if ! has git; then
    [ -n "$DRY" ] || die "git 없음 → 설치한 뒤 새 터미널에서 다시 실행: $(guide git)"
    NO_GIT=1
  fi
fi
[ -n "$NO_GIT" ] || git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "git 저장소가 아니다. git clone 으로 받은 폴더에서 실행한다."

# 2) pull
echo "2) 업데이트"
if [ -n "$NO_GIT" ]; then
  echo "  [dry] git 없음 → 저장소 확인·pull 건너뜀"
elif [ -n "$NO_PULL" ]; then
  ok "pull 건너뜀 (--no-pull)"
elif [ -n "$(git status --porcelain)" ]; then
  git status --short >&2
  die "커밋 안 된 변경이 있어 pull 하지 않았다. 커밋/되돌린 뒤 다시 실행하거나, 이대로 설치하려면 --no-pull"
elif [ -n "$DRY" ]; then
  echo "  [dry] git pull --ff-only"
else
  before="$(git rev-parse HEAD)"
  git pull --ff-only || die "git pull --ff-only 실패 (위 메시지 확인: 로컬 커밋이 갈라졌거나 원격에 닿지 못함)"
  if [ "$(git rev-parse HEAD)" != "$before" ]; then
    ok "새 커밋 받음 → 새 setup.sh 로 다시 실행"
    exec bash "$ROOT/setup.sh" --no-pull ${ORIG_ARGS[@]+"${ORIG_ARGS[@]}"}
  fi
  ok "이미 최신"
fi
COMMIT="-"; [ -n "$NO_GIT" ] || COMMIT="$(git rev-parse --short HEAD)"

# 3) 스크립트 검사
echo "3) 스크립트 검사"
bash "$ROOT/team/scripts/check-scripts.sh" "$ROOT/team/scripts" "$ROOT/setup.sh" "$ROOT/install.sh" \
  || die "스크립트 검사 실패 → \$변수 뒤 한글은 \${변수} 로 고친 뒤 다시 실행"
ok "통과"

# 4) 실행 중 검사: 설치본 cycle.sh/ask.sh 가 돌고 있으면 덮어쓰지 않는다
echo "4) 실행 중인 팀 스크립트 확인"
proc_list() {
  if [ -n "${SETUP_PROC_LIST+x}" ]; then printf '%s\n' "$SETUP_PROC_LIST"; return; fi
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process | ForEach-Object CommandLine" 2>/dev/null | tr -d '\r' || true ;;
    *) ps -axo command 2>/dev/null || ps -ef 2>/dev/null || true ;;
  esac
}
# 실행 중인 cycle.sh/ask.sh 줄만 고른다 (stdin: 프로세스 명령줄).
#  - bash/sh 로 실행 중: 인터프리터 옵션을 건너뛴다 (-e, -o/-O/+o 값, --rcfile/--init-file 값, --). -c 는 명령 문자열이라 제외.
#    ps 는 공백 경로를 따옴표 없이 보여 주므로 실행 대상의 끝을 확정할 수 없다. 그래서 「.sh 로 끝나는 후보」를 앞에서부터 늘려 가며 본다:
#    다음 글자가 새 인수처럼 보이면(/ ~ - " C:\ 로 시작하거나 끝) 거기서 멈추고, 아니면(상대 경로·일반 단어) 공백이 든 경로일 수 있어 다음 .sh 까지 늘린다.
#    지나온 후보 중 하나라도 cycle.sh/ask.sh 면 실행 중으로 본다 (놓치는 것보다 멈추는 쪽이 안전).
#  - 스크립트를 직접 실행 중: 첫 토큰이 cycle.sh/ask.sh 인 줄. Windows 명령줄의 "C:\...\bash.exe" 도 본다.
# less cycle.sh, recycle.sh, ask.sh.bak, bash backup.sh /x/cycle.sh, bash --rcfile cycle.sh x.sh 는 제외.
running_team_scripts() {
  awk '
    function is_team(s) { return s ~ /(^|[\/\\"])(cycle|ask)\.sh"?$/ }
    {
      line = $0
      if (match(line, /^"?([^ \t"]*[\/\\])?(cycle|ask)\.sh"?([ \t]|$)/)) { print; next }
      if (!match(line, /(^|[ \t\/\\"])(ba)?sh(\.exe)?"?[ \t]+/)) next
      rest = substr(line, RSTART + RLENGTH)
      while (rest ~ /^[-+]/) {
        if (rest ~ /^--([ \t]|$)/) { sub(/^--[ \t]*/, "", rest); break }
        if (rest ~ /^-[A-Za-z]*c([ \t]|$)/) next
        if (rest ~ /^--(rcfile|init-file)[ \t]+[^ \t]+/) sub(/^--[a-z-]+[ \t]+[^ \t]+[ \t]*/, "", rest)
        else if (rest ~ /^[-+][A-Za-z]*[oO][ \t]+[^ \t]+/) sub(/^[-+][A-Za-z]*[oO][ \t]+[^ \t]+[ \t]*/, "", rest)
        else sub(/^[^ \t]+[ \t]*/, "", rest)
      }
      end = 0
      while (match(substr(rest, end + 1), /\.sh("|[ \t]|$)/)) {
        end = end + RSTART + 2
        if (is_team(substr(rest, 1, end))) { print; next }
        tail = substr(rest, end + 1); sub(/^"?[ \t]*/, "", tail)
        if (tail == "" || tail ~ /^([\/~"-]|[A-Za-z]:[\\\/])/) next
      }
    }'
}
running="$(proc_list | running_team_scripts || true)"
if [ -n "$running" ]; then
  printf '    %s\n' "$running" >&2
  die "cycle.sh / ask.sh 가 실행 중이라 설치하지 않았다 (설치본을 덮어쓰지 않기 위해). 끝난 뒤 다시 실행한다."
fi
ok "없음"

# 5) 도구
echo "5) 도구 확인"
for t in $TOOLS; do check_tool "$t"; done

# 6) install.sh
echo "6) 팀 파일 설치 (install.sh)"
set +e
if [ -n "$DRY" ]; then DRY_RUN=1 SKIP_CHECK=1 bash "$ROOT/install.sh"; else SKIP_CHECK=1 bash "$ROOT/install.sh"; fi
irc=$?
set -e
if [ "$irc" = 0 ]; then INSTALL="✅"; [ -n "$DRY" ] && INSTALL="✅ (dry-run)"; else INSTALL="❌ (exit $irc)"; fi

# 7) 로그인 상태
echo "7) 로그인 상태"
LOGIN_CLAUDE="-"; LOGIN_CODEX="-"
if has claude; then
  chelp="$(claude --help 2>/dev/null || true)"
  if printf '%s\n' "$chelp" | grep -qE '^[[:space:]]+auth[[:space:]]'; then
    if claude auth status >/dev/null 2>&1; then LOGIN_CLAUDE="✅"; ok "claude 로그인됨"
    else LOGIN_CLAUDE="❌"; warn "claude 로그인 안 됨 → claude auth login"; fi
  else LOGIN_CLAUDE="?"; warn "claude 로그인 확인 명령 없음 → claude 를 실행해 /login"; fi
fi
if has codex; then
  if codex login status >/dev/null 2>&1; then LOGIN_CODEX="✅"; ok "codex 로그인됨"
  else LOGIN_CODEX="❌"; warn "codex 로그인 안 됨 → codex login"; fi
fi

# 8) 요약
echo
echo "요약"
echo "  | 항목 | 상태 |"
echo "  |---|---|"
echo "  | 저장소 커밋 | $COMMIT |"
echo "  | 설치 | $INSTALL |"
for t in $TOOLS; do if has "$t"; then echo "  | $t | ✅ |"; else echo "  | $t | ❌ |"; fi; done
echo "  | claude 로그인 | $LOGIN_CLAUDE |"
echo "  | codex 로그인 | $LOGIN_CODEX |"
exit "$irc"
