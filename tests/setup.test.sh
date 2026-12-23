#!/usr/bin/env bash
# setup.sh / install.sh / setup.ps1 / README 단위 테스트 (스펙 .team/specs/setup.md AC1~AC6).
# 실제 ~/.claude, brew/winget, 프로세스 목록, 이 저장소의 git pull 은 쓰지 않는다:
#   CLAUDE_HOME=임시 폴더, PATH=필요한 도구만 링크한 임시 bin(+가짜 brew·claude·codex),
#   임시 origin/clone 저장소.
# 사용: bash tests/setup.test.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
fail=0
pass() { echo "  ok   $*"; }
bad() { echo "  FAIL $*"; fail=1; }

SYS_PATH="$PATH"
# mkbin <폴더> <도구...> : 지금 PATH 에서 찾은 도구만 링크한 bin 폴더
# Git Bash 의 ln -s 는 파일을 복사하고, 복사한 exe 는 옆에 DLL 이 없어 실행되지 않는다. 그래서 원본을 부르는 스크립트를 둔다.
# git 은 pull 때 PATH 의 sh 를 직접 실행하는데 스크립트로 된 sh 는 실행하지 못한다. git 에만 원래 PATH 를 준다.
mkbin() {
  local d="$1" t p pre; shift; mkdir -p "$d"
  for t in "$@"; do
    p="$(PATH="$SYS_PATH" command -v "$t" || true)"; [ -n "$p" ] || continue
    case "$(uname -s)" in
      MINGW*|MSYS*)
        case "$p" in /*) ;; *) continue ;; esac   # 셸 내장 명령은 파일이 없다
        pre=""; [ "$t" != git ] || pre="PATH='$SYS_PATH' "
        printf '#!/bin/sh\n%sexec "%s" "$@"\n' "$pre" "$p" > "$d/$t"; chmod +x "$d/$t" ;;
      *) ln -sf "$p" "$d/$t" ;;
    esac
  done
}
BASE_TOOLS="bash sh env ps grep sed awk date cp mkdir cmp diff chmod mv rm ls sort dirname basename touch cat head tail mktemp uname tr wc cut xargs find tee printf sleep"
mkbin "$TMP/bin-nopy" $BASE_TOOLS git
mkbin "$TMP/bin-py" $BASE_TOOLS git python3

# 가짜 도구: 받은 인자를 로그에 남긴다
fake() {  # fake <폴더> <이름> <exit> [출력]
  mkdir -p "$1"
  printf '#!/bin/sh\necho "%s $*" >> "%s/calls.log"\n%s\nexit %s\n' "$2" "$TMP" "${4:+echo \"$4\"}" "$3" > "$1/$2"
  chmod +x "$1/$2"
}
fake "$TMP/brew-ok" brew 0
fake "$TMP/brew-bad" brew 1
calls() { cat "$TMP/calls.log" 2>/dev/null || true; }

# 임시 origin + 작업 clone (저장소 파일 복사본)
G() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }
SRC="$TMP/src"; mkdir -p "$SRC"
( cd "$ROOT" && cp -R .gitattributes agents team skills install.sh setup.sh claude-md-team-block.md "$SRC/" )
find "$SRC" -name __pycache__ -type d -prune -exec rm -rf {} +
G init -q "$SRC"; G -C "$SRC" add -A; G -C "$SRC" commit -qm init
G clone -q --bare "$SRC" "$TMP/origin.git"
G -C "$SRC" remote add origin "$TMP/origin.git"
newkit() {  # newkit <폴더> : origin 을 clone
  rm -rf "$1"; G clone -q "$TMP/origin.git" "$1"
}
upstream_commit() {  # origin 에 커밋 하나 추가
  echo "x$RANDOM" >> "$SRC/team/CHANGELOG.md"; G -C "$SRC" commit -qam up; G -C "$SRC" push -q origin HEAD:main
}
# run_setup <kit> <bin> <home> [옵션...] : stdin 없음
run_setup() {
  local kit="$1" bin="$2" home="$3"; shift 3
  set +e
  out="$(env -i HOME="$TMP/userhome" PATH="$bin" CLAUDE_HOME="$home" \
        bash "$kit/setup.sh" "$@" </dev/null 2>&1)"; rc=$?
  set -e
}
head_of() { git -C "$1" rev-parse HEAD; }
mkdir -p "$TMP/userhome"

# ---------- AC1 ----------
K="$TMP/k1"; newkit "$K"; upstream_commit
echo dirty >> "$K/team/CHANGELOG.md"; h0="$(head_of "$K")"
run_setup "$K" "$TMP/bin-py" "$TMP/h1"
if [ "$rc" != 0 ] && [ "$(head_of "$K")" = "$h0" ] && [ ! -e "$TMP/h1" ] && printf '%s' "$out" | grep -q -- '--no-pull'; then
  pass "ac1_dirty_stops"; else bad "ac1_dirty_stops: rc=$rc $out"; fi
run_setup "$K" "$TMP/bin-py" "$TMP/h1b" --no-pull
if [ "$rc" = 0 ] && [ "$(head_of "$K")" = "$h0" ] && [ -f "$TMP/h1b/agents/chief.md" ]; then
  pass "ac1_no_pull_continues"; else bad "ac1_no_pull_continues: rc=$rc $out"; fi

K="$TMP/k1c"; newkit "$K"; upstream_commit
run_setup "$K" "$TMP/bin-py" "$TMP/h1c" --dry-run
if [ "$rc" = 0 ] && [ "$(head_of "$K")" != "$(head_of "$TMP/origin.git")" ] && [ ! -e "$TMP/h1c" ]; then
  pass "dry_run_no_pull_no_install"; else bad "dry_run_no_pull_no_install: rc=$rc $out"; fi
run_setup "$K" "$TMP/bin-py" "$TMP/h1c"
if [ "$rc" = 0 ] && [ "$(head_of "$K")" = "$(head_of "$TMP/origin.git")" ] && [ -f "$TMP/h1c/agents/chief.md" ]; then
  pass "clean_pulls_and_installs"; else bad "clean_pulls_and_installs: rc=$rc $out"; fi
if printf '%s' "$out" | grep -q "$(git -C "$K" rev-parse --short HEAD)"; then
  pass "summary_commit"; else bad "summary_commit: $out"; fi

# pull 실패 (ff 불가) → 멈춤
K="$TMP/k1d"; newkit "$K"; upstream_commit
echo local >> "$K/README.local"; G -C "$K" add README.local; G -C "$K" commit -qm local
run_setup "$K" "$TMP/bin-py" "$TMP/h1d"
if [ "$rc" != 0 ] && [ ! -e "$TMP/h1d" ]; then pass "pull_fail_stops"; else bad "pull_fail_stops: rc=$rc $out"; fi

# git 저장소가 아니면 멈춤
NG="$TMP/notgit"; mkdir -p "$NG"; cp -R "$SRC/." "$NG/"; rm -rf "$NG/.git"
run_setup "$NG" "$TMP/bin-py" "$TMP/hng" --no-pull
if [ "$rc" != 0 ] && [ ! -e "$TMP/hng" ]; then pass "not_git_stops"; else bad "not_git_stops: rc=$rc $out"; fi

# 검사 실패 → 멈춤
K="$TMP/kchk"; newkit "$K"
printf '%s\n' '#!/usr/bin/env bash' 'echo "$round회차"' > "$K/team/scripts/broken.sh"
run_setup "$K" "$TMP/bin-py" "$TMP/hchk" --no-pull
if [ "$rc" != 0 ] && [ ! -e "$TMP/hchk" ] && printf '%s' "$out" | grep -q 'broken.sh:2:'; then
  pass "check_scripts_fail_stops"; else bad "check_scripts_fail_stops: rc=$rc $out"; fi

# ---------- v4.0: 지운 스크립트 정리, 새 스킬 ----------
OLD_SCRIPTS="_herdr.sh _lock.sh _members.sh ask.sh cycle.sh memo.sh run-cycle.sh spawn.sh"
K="$TMP/k2"; newkit "$K"
run_setup "$K" "$TMP/bin-py" "$TMP/h2" --no-pull
miss=""; for s in $OLD_SCRIPTS; do [ ! -e "$TMP/h2/team/scripts/$s" ] || miss="$miss $s"; done
if [ "$rc" = 0 ] && [ -z "$miss" ] && cmp -s "$K/skills/team/chief/SKILL.md" "$TMP/h2/skills/chief/SKILL.md"; then
  pass "v4_fresh_install"; else bad "v4_fresh_install: rc=$rc old=[$miss] $out"; fi
if ! printf '%s' "$out" | grep -qi herdr; then pass "v4_no_herdr"; else bad "v4_no_herdr: $out"; fi

H2="$TMP/h2b"; mkdir -p "$H2/team/scripts"
for s in $OLD_SCRIPTS mine.sh dispatch.sh; do echo "old $s" > "$H2/team/scripts/$s"; done
run_setup "$K" "$TMP/bin-py" "$H2" --no-pull
miss=""; for s in $OLD_SCRIPTS; do
  [ ! -e "$H2/team/scripts/$s" ] && [ "$(cat "$H2"/backup-team-*/team/scripts/"$s" 2>/dev/null)" = "old $s" ] || miss="$miss $s"; done
if [ "$rc" = 0 ] && [ -z "$miss" ] && [ "$(cat "$H2/team/scripts/mine.sh")" = "old mine.sh" ] && [ "$(cat "$H2/team/scripts/dispatch.sh" 2>/dev/null)" = "old dispatch.sh" ]; then
  pass "v4_old_scripts_backed_up"; else bad "v4_old_scripts_backed_up: rc=$rc [$miss] $out"; fi
sleep 1; run_setup "$K" "$TMP/bin-py" "$H2" --no-pull
if [ "$rc" = 0 ] && [ "$(ls -d "$H2"/backup-team-* | wc -l | tr -d ' ')" = 1 ]; then pass "v4_rerun_no_backup"; else bad "v4_rerun_no_backup: rc=$rc"; fi


# ---------- v5.0 AC1: 빈 설치 폴더 ----------
K="$TMP/k5"; newkit "$K"
run_setup "$K" "$TMP/bin-py" "$TMP/h5" --no-pull
H="$TMP/h5"
a="$(cd "$H/agents" && ls | tr '\n' ' ')"; sk="$(cd "$H/skills" && ls | tr '\n' ' ')"
tm="$(cd "$H/team" && find . -type f | sort | tr '\n' ' ')"
if [ "$rc" = 0 ] && [ "$a" = "chief.md librarian.md qa.md " ] \
   && [ "$sk" = "chief coding-conventions conventions-fastapi conventions-nestjs conventions-spring " ] \
   && [ "$tm" = "./CHANGELOG.md ./scripts/check-scripts.sh " ]; then
  pass "v5_ac1_fresh_layout"; else bad "v5_ac1_fresh_layout: rc=$rc agents=[$a] skills=[$sk] team=[$tm]"; fi

# ---------- v5.0 AC2: v4.1 설치본 정리 ----------
H="$TMP/h5b"; mkdir -p "$H/agents" "$H/skills/dev" "$H/skills/qa" "$H/team/scripts"
echo "old dev" > "$H/agents/dev.md"; echo "old sdev" > "$H/skills/dev/SKILL.md"; echo "old sqa" > "$H/skills/qa/SKILL.md"
echo "old members" > "$H/team/members.md"; echo "old gu.sh" > "$H/team/scripts/graph-update.sh"
echo "old gu.py" > "$H/team/scripts/graph_update.py"; echo "mine" > "$H/team/scripts/mine.sh"
run_setup "$K" "$TMP/bin-py" "$H" --no-pull
B="$(ls -d "$H"/backup-team-* 2>/dev/null | head -1)"
gone=1; for p in agents/dev.md skills/dev skills/qa team/members.md team/scripts/graph-update.sh team/scripts/graph_update.py; do [ ! -e "$H/$p" ] || gone=0; done
moved=0
[ "$(cat "$B/agents/dev.md" 2>/dev/null)" = "old dev" ] && [ "$(cat "$B"/skills*/dev/SKILL.md 2>/dev/null)" = "old sdev" ] \
 && [ "$(cat "$B"/skills*/qa/SKILL.md 2>/dev/null)" = "old sqa" ] && [ "$(cat "$B/team/members.md" 2>/dev/null)" = "old members" ] \
 && [ "$(cat "$B/team/scripts/graph-update.sh" 2>/dev/null)" = "old gu.sh" ] && [ "$(cat "$B/team/scripts/graph_update.py" 2>/dev/null)" = "old gu.py" ] && moved=1
if [ "$rc" = 0 ] && [ "$gone" = 1 ] && [ "$moved" = 1 ] && [ "$(cat "$H/team/scripts/mine.sh")" = "mine" ]; then
  pass "v5_ac2_v41_cleanup"; else bad "v5_ac2_v41_cleanup: rc=$rc gone=$gone moved=$moved $out"; fi
sleep 1; run_setup "$K" "$TMP/bin-py" "$H" --no-pull
if [ "$rc" = 0 ] && [ "$(ls -d "$H"/backup-team-* | wc -l | tr -d ' ')" = 1 ]; then pass "v5_ac2_rerun_no_backup"; else bad "v5_ac2_rerun_no_backup: rc=$rc"; fi

# ---------- AC3 ----------
K="$TMP/k3"; newkit "$K"; rm -f "$TMP/calls.log"
mkbin "$TMP/bin3" $BASE_TOOLS git; ln -sf "$TMP/brew-ok/brew" "$TMP/bin3/brew"
run_setup "$K" "$TMP/bin3" "$TMP/h3" --dry-run
# setup.sh 4) 절에 도구마다 안내 한 줄 (install.sh 의 1) 안내와 섞이지 않게 4) 절만 본다)
tools_sect() { printf '%s\n' "$out" | sed -n '/^4) 도구 확인/,/^5) /p'; }
miss=""; for t in python claude codex; do tools_sect | grep -qE "^  (\[dry\] |! )$t 없음 → " || miss="$miss $t"; done
if [ "$rc" = 0 ] && [ -z "$(calls)" ] && [ ! -e "$TMP/h3" ] && [ -z "$miss" ] && printf '%s' "$out" | grep -q 'brew install'; then
  pass "ac3_dry_run_guidance_only"; else bad "ac3_dry_run_guidance_only: rc=$rc miss=[$miss] calls=[$(calls)] $out"; fi

mkbin "$TMP/bin3b" $BASE_TOOLS git python3; ln -sf "$TMP/brew-ok/brew" "$TMP/bin3b/brew"; rm -f "$TMP/calls.log"
run_setup "$K" "$TMP/bin3b" "$TMP/h3b" --no-pull
if [ "$rc" = 0 ] && [ -z "$(calls)" ] && printf '%s' "$out" | grep -q '\[y/N\]' && [ -f "$TMP/h3b/agents/chief.md" ]; then
  pass "ac3_default_no"; else bad "ac3_default_no: rc=$rc calls=[$(calls)] $out"; fi

rm -f "$TMP/calls.log"
run_setup "$K" "$TMP/bin3b" "$TMP/h3c" --no-pull --yes
if [ "$rc" = 0 ] && calls | grep -q '^brew install.*codex' && calls | grep -q '^brew install.*claude'; then
  pass "yes_installs"; else bad "yes_installs: rc=$rc calls=[$(calls)] $out"; fi

mkbin "$TMP/bin3d" $BASE_TOOLS git python3; ln -sf "$TMP/brew-bad/brew" "$TMP/bin3d/brew"; rm -f "$TMP/calls.log"
run_setup "$K" "$TMP/bin3d" "$TMP/h3d" --no-pull --yes
if [ "$rc" = 0 ] && [ -n "$(calls)" ] && [ -f "$TMP/h3d/agents/chief.md" ]; then
  pass "install_fail_continues"; else bad "install_fail_continues: rc=$rc $out"; fi

# 설치 수단 없음 → 안내만, 계속
rm -f "$TMP/calls.log"
run_setup "$K" "$TMP/bin-py" "$TMP/h3e" --no-pull --yes
if [ "$rc" = 0 ] && [ -z "$(calls)" ] && [ -f "$TMP/h3e/agents/chief.md" ] && printf '%s' "$out" | grep -q 'codex'; then
  pass "no_manager_guidance"; else bad "no_manager_guidance: rc=$rc $out"; fi

# git 없음: 저장소 확인 전에 도구 확인으로 간다 (dry-run 안내, --yes 설치 시도, 수단 없으면 안내 후 멈춤)
mkbin "$TMP/bin-nogit" $BASE_TOOLS python3; ln -sf "$TMP/brew-ok/brew" "$TMP/bin-nogit/brew"; rm -f "$TMP/calls.log"
run_setup "$K" "$TMP/bin-nogit" "$TMP/hg1" --dry-run
miss=""; for t in git claude codex; do tools_sect | grep -qE "^  (\[dry\] |! )$t 없음 → " || miss="$miss $t"; done
if [ "$rc" = 0 ] && [ -z "$(calls)" ] && [ ! -e "$TMP/hg1" ] && [ -z "$miss" ] && tools_sect | grep -q 'brew install git'; then
  pass "no_git_dry_run_guidance"; else bad "no_git_dry_run_guidance: rc=$rc miss=[$miss] calls=[$(calls)] $out"; fi
rm -f "$TMP/calls.log"
run_setup "$K" "$TMP/bin-nogit" "$TMP/hg2" --no-pull --yes
if [ "$rc" != 0 ] && calls | grep -q '^brew install git' && ! calls | grep -qv '^brew install git' && [ ! -e "$TMP/hg2" ] && printf '%s' "$out" | grep -q 'git 없음'; then
  pass "no_git_yes_tries_install_then_stops"; else bad "no_git_yes_tries_install_then_stops: rc=$rc calls=[$(calls)] $out"; fi
mkbin "$TMP/bin-nogit2" $BASE_TOOLS python3
run_setup "$K" "$TMP/bin-nogit2" "$TMP/hg3" --no-pull
if [ "$rc" != 0 ] && [ ! -e "$TMP/hg3" ] && printf '%s' "$out" | grep -q 'git-scm.com'; then
  pass "no_git_no_manager_guidance_stops"; else bad "no_git_no_manager_guidance_stops: rc=$rc $out"; fi

# python 없음: 파일을 하나도 바꾸지 않고 실패 (반쯤 설치된 상태를 남기지 않음)
run_setup "$K" "$TMP/bin-nopy" "$TMP/hp1" --no-pull
if [ "$rc" != 0 ] && [ ! -e "$TMP/hp1/agents" ] && [ ! -e "$TMP/hp1/CLAUDE.md" ] && printf '%s' "$out" | grep -q 'python 없음'; then
  pass "no_python_no_partial_install"; else bad "no_python_no_partial_install: rc=$rc $(ls -R "$TMP/hp1" 2>/dev/null | head -5) $out"; fi

# 로그인 상태: claude 미로그인, codex 로그인
mkbin "$TMP/bin3f" $BASE_TOOLS git python3
fake "$TMP/bin3f" claude 1 "  auth   Manage authentication"
fake "$TMP/bin3f" codex 0 "Logged in using ChatGPT"
run_setup "$K" "$TMP/bin3f" "$TMP/h3f" --no-pull
if [ "$rc" = 0 ] && printf '%s' "$out" | grep -q 'claude auth login' && ! printf '%s' "$out" | grep -q 'codex login$'; then
  pass "login_status"; else bad "login_status: rc=$rc $out"; fi

# 모르는 옵션
run_setup "$K" "$TMP/bin-py" "$TMP/hx" --force
if [ "$rc" != 0 ] && [ ! -e "$TMP/hx" ]; then pass "unknown_option"; else bad "unknown_option: rc=$rc $out"; fi

# ---------- AC4 (install.sh 백업) ----------
inst() { env -i HOME="$TMP/userhome" PATH="$TMP/bin-py" CLAUDE_HOME="$1" ${KEEP:+KEEP_BACKUPS=$KEEP} bash "$ROOT/install.sh" >/dev/null 2>&1; }
nbak() { ls -d "$1"/backup-team-* 2>/dev/null | wc -l | tr -d ' '; }
H4="$TMP/h4"; mkdir -p "$H4/agents"; echo old > "$H4/agents/dev.md"; echo "# 내 설정" > "$H4/CLAUDE.md"
inst "$H4"; n1="$(nbak "$H4")"; sleep 1; inst "$H4"; n2="$(nbak "$H4")"
if [ "$n1" = 1 ] && [ "$n2" = 1 ]; then pass "ac4_no_new_backup"; else bad "ac4_no_new_backup: $n1 → $n2"; fi
H4="$TMP/h4b"; inst "$H4"; sleep 1; inst "$H4"
if [ "$(nbak "$H4")" = 0 ]; then pass "ac4_fresh_no_backup"; else bad "ac4_fresh_no_backup: $(nbak "$H4")"; fi

H4="$TMP/h4c"; inst "$H4"
for i in 1 2 3 4 5 6 7; do mkdir -p "$H4/backup-team-20200101-00000$i"; done
echo changed >> "$H4/agents/qa.md"; inst "$H4"
kept="$(cd "$H4" && ls -d backup-team-* | tr '\n' ' ')"
if [ "$(nbak "$H4")" = 5 ] && [ ! -d "$H4/backup-team-20200101-000003" ] && [ -d "$H4/backup-team-20200101-000004" ] \
   && [ -f "$(ls -d "$H4"/backup-team-2026* "$H4"/backup-team-20[3-9]* 2>/dev/null | head -1)/agents/qa.md" ]; then
  pass "ac4_keep_5"; else bad "ac4_keep_5: $kept"; fi
KEEP=2 inst "$H4"
if [ "$(nbak "$H4")" = 2 ]; then pass "keep_backups_env"; else bad "keep_backups_env: $(nbak "$H4")"; fi
KEEP=""

# ---------- AC9 (KEEP_BACKUPS 검증) ----------
for v in bad 0 -1; do
  H9="$TMP/h9"; rm -rf "$H9"; inst "$H9"
  for i in 1 2 3 4 5 6 7; do mkdir -p "$H9/backup-team-20200101-00000$i"; done
  set +e; o9="$(env -i HOME="$TMP/userhome" PATH="$TMP/bin-py" CLAUDE_HOME="$H9" KEEP_BACKUPS="$v" bash "$ROOT/install.sh" 2>&1)"; r9=$?; set -e
  if [ "$r9" != 0 ] && [ "$(nbak "$H9")" = 7 ] && printf '%s' "$o9" | grep -q 'KEEP_BACKUPS'; then
    pass "ac9_keep_backups_invalid [$v]"; else bad "ac9_keep_backups_invalid [$v]: rc=$r9 n=$(nbak "$H9") $o9"; fi
done

# install.sh 도구 목록에 codex
out="$(env -i HOME="$TMP/userhome" PATH="$TMP/bin-py" CLAUDE_HOME="$TMP/h4d" DRY_RUN=1 bash "$ROOT/install.sh" 2>&1 || true)"
if printf '%s' "$out" | sed -n '/^1)/,/^2)/p' | grep -q 'codex 없음'; then
  pass "install_checks_codex"; else bad "install_checks_codex"; fi

# ---------- AC5 (setup.ps1 정적 확인) ----------
# check_ps1 <파일> : 찾는 순서 git 설치 경로 bin\bash.exe → PATH bash(WSL 제외) → 그 밖의 후보, 마지막은 setup.sh 실행 + exit $LASTEXITCODE
check_ps1() {
  local f="$1" gi pi oi wi ai last prev
  [ -f "$f" ] && grep -qi 'System32' "$f" && grep -q 'Git.Git' "$f" && grep -q 'setup.sh' "$f" || return 1
  gi="$(grep -n "Join-Path \$gitRoot 'bin.bash.exe'" "$f" | head -1 | cut -d: -f1)"
  pi="$(grep -n 'Get-Command bash' "$f" | head -1 | cut -d: -f1)"
  oi="$(grep -nE 'usr.bin.bash|ProgramFiles|LOCALAPPDATA' "$f" | grep -v '^[0-9]*:#' | head -1 | cut -d: -f1)"
  [ -n "$gi" ] && [ -n "$pi" ] && [ "$gi" -lt "$pi" ] || return 1
  [ -z "$oi" ] || [ "$oi" -gt "$pi" ] || return 1
  # 기본 설치 폴더 등 스펙 밖 후보는 winget 설치 직후 재탐색(-AfterInstall)에서만 본다
  if [ -n "$oi" ]; then
    sed -n "${pi},${oi}p" "$f" | grep -q 'if (\$AfterInstall)' || return 1
    grep -qE '^\$bash = Find-GitBash[[:space:]]*$' "$f" || return 1
    wi="$(grep -n '& winget install' "$f" | head -1 | cut -d: -f1)"; ai="$(grep -n '= Find-GitBash -AfterInstall' "$f" | head -1 | cut -d: -f1)"
    [ -n "$wi" ] && [ -n "$ai" ] && [ "$wi" -lt "$ai" ] || return 1
  fi
  last="$(grep -v '^[[:space:]]*$' "$f" | tail -1 | tr -d '\r')"; prev="$(grep -v '^[[:space:]]*$' "$f" | tail -2 | head -1 | tr -d '\r')"
  [ "$last" = 'exit $LASTEXITCODE' ] && printf '%s' "$prev" | grep -qE '^& \$bash .*@args$'
}
PS="$ROOT/setup.ps1"
if check_ps1 "$PS"; then pass "ac5_ps1_static"; else bad "ac5_ps1_static: 순서(git bin\\bash.exe → PATH bash → 기타) 또는 종료 코드 전달"; fi
sed 's/^exit \$LASTEXITCODE/exit 0/' "$PS" > "$TMP/m1.ps1"
if ! check_ps1 "$TMP/m1.ps1"; then pass "ac5_detects_exit0"; else bad "ac5_detects_exit0"; fi
echo "  (setup.ps1 실제 실행은 Windows 에서 tests/setup.ps1.test.ps1)"

# ---------- AC6 (README 설치 절) ----------
# check_readme <파일> : 설치 절의 첫 코드 블록 두 개가 각각 정확히 두 줄 (처음 / 업데이트), mac → Windows 순
check_readme() {
  local sect b1 b2
  sect="$(awk '/^## 설치/{f=1;next} f&&/^## /{exit} f' "$1")"
  b1="$(printf '%s\n' "$sect" | awk '/^```/{n++; next} n==1')"
  b2="$(printf '%s\n' "$sect" | awk '/^```/{n++; next} n==3')"
  [ "$(printf '%s\n' "$b1" | wc -l | tr -d ' ')" = 2 ] && [ "$(printf '%s\n' "$b2" | wc -l | tr -d ' ')" = 2 ] || return 1
  printf '%s\n' "$b1" | sed -n 1p | grep -qE '^git clone [^ ]+claude-agent[^ ]* [^ ]+ && bash [^ ]+/setup\.sh$' &&
  printf '%s\n' "$b1" | sed -n 2p | grep -qE '^bash [^ ]+/setup\.sh$' &&
  printf '%s\n' "$b2" | sed -n 1p | grep -qE '^git clone [^ ]+claude-agent[^ ]* [^ ]+; powershell -ExecutionPolicy Bypass -File [^ ]+setup\.ps1$' &&
  printf '%s\n' "$b2" | sed -n 2p | grep -qE '^powershell -ExecutionPolicy Bypass -File [^ ]+setup\.ps1$'
}
if check_readme "$ROOT/README.md"; then pass "ac6_readme"; else bad "ac6_readme"; fi
awk '{print} /^bash ~\/claude-agent\/setup.sh$/ && !d {d=1}' "$ROOT/README.md" | awk 'NR>1 && prev ~ /^git clone .*setup.sh$/ && !d {print "echo hi"; d=1} {print; prev=$0}' > "$TMP/m1.md"
if ! check_readme "$TMP/m1.md"; then pass "ac6_detects_extra_cmd"; else bad "ac6_detects_extra_cmd"; fi

# ---------- 새 스크립트 검사 ----------
if bash "$ROOT/team/scripts/check-scripts.sh" "$ROOT/setup.sh" "$ROOT/install.sh"; then pass "check_scripts_new"; else bad "check_scripts_new"; fi

[ "$fail" = 0 ] && echo "전부 통과" || { echo "실패 있음"; exit 1; }
