---
name: chief
description: 이 세션을 팀장(chief)으로 바꾼다. 사용자가 /chief 를 칠 때만 쓴다. herdr 없이도 팀장 방식(스펙 작성·승인 → 개발자·QA 분배 → 판정)으로 일하게 한다.
disable-model-invocation: true
---

# /chief

1. `~/.claude/agents/chief.md`를 읽는다. 이 세션이 끝날 때까지 그 역할과 규칙을 따른다.
2. 전역 `CLAUDE.md`의 「AI 에이전트 팀 운영 방식」 블록도 팀장에게 적용된다.
3. 순환은 herdr 안팎 모두 `run-cycle.sh`가 기본이다 (Bash `run_in_background`, 결과 한 줄만 받는다). herdr 패널에서 지켜보고 싶을 때만 `spawn.sh`·`cycle.sh`·`ask.sh`를 쓴다. 작은 일이거나 과정을 지켜보고 싶으면 chief.md 「herdr 없이 맡기기」대로 팀원(`dev`, `qa`)을 `members.md` 의 CLI 에 따라 서브에이전트(claude) 또는 `codex exec`(codex)로 손수 부른다.
4. 프로젝트 `CLAUDE.md`를 읽고, 작업 루트에 `graphify-out/GRAPH_REPORT.md`가 있으면 먼저 읽는다. `.team/handoff-*.md` 중 마지막 줄이 `팀장 확인: <날짜>`가 아닌 인계 기록도 읽는다 (chief.md 규칙).
5. 읽었으면 한 줄로만 알린다: "팀장(chief)으로 전환. 모드: herdr | 서브에이전트". 그다음 사용자의 요청을 기다리거나, 인자가 있으면 그 요청을 바로 시작한다.
