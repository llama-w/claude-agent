# 팀원 구성

누가 어떤 CLI와 모델로 도는지 기록하는 **단일 출처**. `scripts/spawn.sh`가 아래 표를 읽어 패널을 만든다.
모델이나 CLI를 바꾸면 이 표를 고치고 `CHANGELOG.md`에 이유를 남긴다.
원본: `E:\memo\개발도구\herdr로 AI 에이전트 팀 세팅하기 (회사 적용용).md` (team 0.7.0)

## 구성

| 역할 | CLI | 모델 | effort | 탭 | 비고 |
|---|---|---|---|---|---|
| chief | claude | opus | | team-leader | 메인 세션. spawn 대상 아님 (모델은 세션의 `/model`로 정함) |
| planner | claude | opus | | team-leader | |
| dev | claude | sonnet | | dev-team | |
| qa | codex | gpt-5.6-sol | low | dev-team | 구현(Claude)과 검증(OpenAI)을 다른 회사 모델로 나눈다 |
| dev-claude | claude | sonnet | | dev-team | dev 가 codex 일 때 FAIL 2회 뒤 넘겨받는 Claude 개발자. 필요할 때만 뜸 |
| qa-claude | claude | sonnet | | dev-team | Claude QA 가 필요할 때 `TEST_ROLE=qa-claude`. 평소에는 띄우지 않음 |
| dev-b | claude | sonnet | | dev-team-b | 병렬 쌍(필요할 때만 띄움). 역할 정의는 dev |
| qa-b | codex | gpt-5.6-sol | low | dev-team-b | 병렬 쌍. 역할 정의는 qa |

- 역할 이름 뒤 `-<접미사>` 행은 같은 역할 정의를 쓰는 변형이다 (`dev-claude` → `dev.md`). `spawn.sh` 를 인자 없이 돌리면 접미사 행은 띄우지 않는다.

- **팀 = 워크스페이스**: 프로젝트마다 herdr 워크스페이스 하나, 팀 하나 (예: `daejeon-didim`, `daejeon-forest`). herdr 에이전트 이름은 전역이라 `<워크스페이스 라벨>-<역할>`로 짓고, 스크립트는 현재 워크스페이스 안에서만 역할을 찾는다 (`_herdr.sh`의 `agent_pane`).
- **역할**: `~/.claude/agents/<역할>.md`가 역할 정의다 (`--agent <역할>`).
- **CLI**: herdr `agent start --kind` 값. `claude`, `codex` 지원. 어느 역할이든 이 칸만 바꾸면 옮겨 간다. codex 는 `--agent`가 없어 첫 프롬프트로 역할 파일을 읽히고, 대화를 비운 뒤(`/new`)에도 다시 읽힌다.
- **effort**: 빈칸이면 CLI 기본값. codex → `-c model_reasoning_effort=<값>`, claude → `--effort <값>` (low, medium, high, xhigh, max). 전역 `~/.codex/config.toml` 은 건드리지 않는다.
- **실패 대응**: dev 가 claude 면 같은 태스크 FAIL 2회 → opus. dev 가 codex 면 FAIL 2회 → `dev-claude`(sonnet)에게 넘기고, 또 FAIL 이면 opus (`cycle.sh`).
- **탭**: 같은 탭의 팀원은 표의 행 순서대로 왼쪽부터 나란히. 팀장 탭은 팀장이 맨 왼쪽.

```
탭 team-leader                       탭 dev-team
┌────────────────┬────────────────┐  ┌────────────────┬────────────────┐
│ chief (팀장)   │ planner        │  │ dev            │ qa             │
└────────────────┴────────────────┘  └────────────────┴────────────────┘
```

- 사용자는 팀장 탭만 본다. 구현 진행은 필요할 때 `dev-team` 탭에서 본다.
- 병렬 쌍을 추가하면 쌍마다 탭을 하나 더 둔다 (예: `dev-team-rc`). 필요해질 때만.

## 볼트

| 역할 | CLI | 모델 | 워크스페이스 | 비고 |
|---|---|---|---|---|
| librarian | claude | opus | memo | 볼트의 메인 세션. spawn 대상 아님. 볼트 폴더에서 `claude --agent librarian` 으로 직접 연다 |

- 이 표는 `spawn.sh`가 읽지 않는다 (`## 구성` 표만 읽음). 볼트에는 팀원을 띄우지 않는다.
- 프로젝트 팀장은 `memo.sh "<요청>"`로 사서에게 볼트 작업을 넘긴다. 워크스페이스 라벨은 `MEMO_WS`로 바꿀 수 있다 (기본 `memo`).
