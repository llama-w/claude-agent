---
name: qa
description: QA(qa)에게 검증을 맡긴다. 사용자가 /qa 를 칠 때만 쓴다. 지금 세션이 검증 기준과 범위를 정리해 members.md 의 CLI(기본 codex)로 QA 를 부른다.
disable-model-invocation: true
---

# /qa

지금 세션이 QA 가 되는 것이 아니다. 지금 세션이 QA 를 부른다.

1. `~/.claude/agents/chief.md` 「맡기는 방법」과 `~/.claude/team/members.md` 의 `qa` 행을 읽는다.
2. 인자와 지금 대화에서 검증 기준(스펙이나 기대 동작)과 범위(커밋 범위나 파일)를 정리한다. 빠진 것이 있고 추측할 수 없으면 사용자에게 한 번에 묻는다.
3. 「맡기는 방법」의 검증 절차대로 QA 를 부른다.
4. 판정과 결함 목록을 짧게 알린다. 사용자가 요청하지 않으면 결함을 고치지 않는다. 인계 기록은 남기지 않는다.
