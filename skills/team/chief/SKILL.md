---
name: chief
description: 이 세션을 팀장(chief)으로 바꾼다. 사용자가 /chief 를 칠 때만 쓴다. 팀장 방식(스펙 작성·승인 → 개발자·QA 분배 → 판정)으로 일하게 한다.
disable-model-invocation: true
---

# /chief

1. `~/.claude/agents/chief.md`를 읽는다. 이 세션이 끝날 때까지 그 역할과 규칙을 따른다.
2. 전역 `CLAUDE.md`의 「AI 에이전트 팀 운영 방식」 블록도 팀장에게 적용된다.
3. 팀원(`dev`, `qa`)은 chief.md 「일의 크기」와 「맡기는 방법」대로 이 세션 안에서 부른다.
4. 프로젝트 `CLAUDE.md`를 읽고, 작업 루트에 `graphify-out/GRAPH_REPORT.md`가 있으면 먼저 읽는다. `.team/handoff-*.md` 중 마지막 줄이 `팀장 확인: <날짜>`가 아닌 인계 기록도 읽는다 (chief.md 규칙).
5. 읽었으면 한 줄로만 알린다: "팀장(chief)으로 전환.". 그다음 사용자의 요청을 기다리거나, 인자가 있으면 그 요청을 바로 시작한다.
