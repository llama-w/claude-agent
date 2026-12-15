#!/usr/bin/env bash
# 실행 중 잠금 파일 (herdr 없이도 쓰는 공용). cycle.sh / ask.sh 가 시작할 때 lock_acquire 를 부르고, setup.sh 가 lock_alive 로 확인한다.
# 잠금 폴더: ${CLAUDE_HOME:-$HOME/.claude}/team/run/   파일: <이름>.<PID>.pid (내용은 PID 한 줄, 이름은 <스크립트>-<작업 폴더 이름>). 같은 이름을 동시에 잡아도 프로세스마다 자기 파일을 가진다.
# 호출하는 스크립트가 EXIT trap 을 따로 걸면 그 안에서 lock_release 도 불러야 한다 (trap EXIT 는 하나뿐이라 덮어쓴다).
LOCK_FILE=""
lock_dir() { echo "${CLAUDE_HOME:-$HOME/.claude}/team/run"; }
lock_release() {
  [ -n "$LOCK_FILE" ] || return 0
  [ "$(cat "$LOCK_FILE" 2>/dev/null)" = "$$" ] && rm -f "$LOCK_FILE"
  LOCK_FILE=""
  return 0
}
# lock_acquire <이름> : 잠금 파일을 쓰고, EXIT·INT·TERM 때 지운다.
lock_acquire() {
  local d; d="$(lock_dir)"
  mkdir -p "$d"
  LOCK_FILE="$d/$1.$$.pid"
  echo "$$" > "$LOCK_FILE"
  trap lock_release EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
}
# lock_alive : 살아 있는 PID 가 적힌 잠금 파일 경로를 한 줄씩 출력한다. 죽은 PID 파일은 지운다.
lock_alive() {
  local d f pid; d="$(lock_dir)"
  for f in "$d"/*.pid; do
    [ -f "$f" ] || continue
    pid="$(head -n 1 "$f" 2>/dev/null | tr -d '[:space:]')"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then echo "$f"; else rm -f "$f"; fi
  done
  return 0
}
