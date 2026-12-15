#!/usr/bin/env bash
# herdr 없이 쓰는 팀원 구성 함수 (cycle.sh 계열과 run-cycle.sh 가 함께 읽는다).
# 팀원 구성 표 (MEMBERS 로 바꿀 수 있다. 테스트용)
MEMBERS="${MEMBERS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/members.md}"
# member_field <역할> <cli|model|effort|tab>: members.md 「## 구성」 표에서 값을 읽는다.
#   표에 없는 역할의 cli 는 claude, 나머지 빈칸은 빈 문자열.
member_field() {
  local v
  v="$(awk -F'|' -v r="$1" -v c="$2" '/^## 구성/{on=1;next} /^## /{on=0}
    on && /^\|/ { for(i=2;i<=6;i++) gsub(/^[ \t]+|[ \t]+$/,"",$i)
      if($2==r){ if(c=="cli")print $3; else if(c=="model")print $4; else if(c=="effort")print $5; else if(c=="tab")print $6; exit } }' "$MEMBERS" 2>/dev/null)"
  [ -z "$v" ] && [ "$2" = cli ] && v=claude
  echo "$v"
}
# 역할 정의 이름: 접미사 행(dev-b, dev-claude)은 같은 역할 정의(dev)를 쓴다
role_base() { echo "${1%%-*}"; }
# role_prompt <역할>: codex 는 --agent 가 없어 첫 프롬프트로 역할 파일을 읽힌다
role_prompt() { echo "~/.claude/agents/$(role_base "$1").md 를 읽고 그 역할과 규칙을 이 세션 끝까지 따르라. 프로젝트 규칙은 CLAUDE.md 를 읽는다. 읽었으면 한 줄로 확인만 하라."; }
# member_exists <역할>: members.md 「## 구성」 표에 그 역할 행이 있으면 0.
member_exists() {
  awk -F'|' -v r="$1" '/^## 구성/{on=1;next} /^## /{on=0}
    on && /^\|/ { x=$2; gsub(/^[ \t]+|[ \t]+$/,"",x); if(x==r){f=1} }
    END{exit f?0:1}' "$MEMBERS" 2>/dev/null
}
