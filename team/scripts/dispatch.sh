#!/usr/bin/env bash
# 역할 에이전트에게 프롬프트를 보내고 끝날 때까지 기다린 뒤 마지막 출력을 보여준다.
# 사용: dispatch.sh <planner|developer|tester> "<프롬프트>"
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"; . "$DIR/_herdr.sh"
ROLE="${1:?role}"; PROMPT="${2:?prompt}"
# 역할 이름은 현재 워크스페이스 안에서 패널로 바꿔 부른다 (팀은 워크스페이스 단위)
T="$(ensure_agent "$ROLE")"; [ -n "$T" ] || { echo "$ROLE 를 띄우지 못했습니다 (spawn.sh $ROLE)" >&2; exit 1; }
"$H" agent prompt "$T" "$PROMPT" --wait --until idle --until blocked
"$H" agent read "$T"
