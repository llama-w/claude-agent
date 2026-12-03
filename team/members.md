# 팀원 구성

누가 어떤 CLI와 모델로 도는지 기록하는 **단일 출처**. `scripts/spawn.sh`가 아래 표를 읽어 패널을 만든다.
모델이나 CLI를 바꾸면 이 표를 고치고 `CHANGELOG.md`에 이유를 남긴다.
원본: `E:\memo\개발도구\herdr로 AI 에이전트 팀 세팅하기 (회사 적용용).md` (team 0.7.0)

## 구성

| 역할 | CLI | 모델 | 탭 | 비고 |
|---|---|---|---|---|
| lead | claude | opus | team-leader | 메인 세션. spawn 대상 아님 (모델은 세션의 `/model`로 정함) |
| planner | claude | opus | team-leader | |
| developer | claude | sonnet | dev-team | |
| tester | claude | sonnet | dev-team | |
| developer-b | claude | sonnet | dev-team-b | 병렬 쌍(필요할 때만 띄움). 역할 정의는 developer |
| tester-b | claude | sonnet | dev-team-b | 병렬 쌍. 역할 정의는 tester |

- **팀 = 워크스페이스**: 프로젝트마다 herdr 워크스페이스 하나, 팀 하나 (예: `daejeon-didim`, `daejeon-forest`). herdr 에이전트 이름은 전역이라 `<워크스페이스 라벨>-<역할>`로 짓고, 스크립트는 현재 워크스페이스 안에서만 역할을 찾는다 (`_herdr.sh`의 `agent_pane`).
- **역할**: `~/.claude/agents/<역할>.md`가 역할 정의다 (`--agent <역할>`).
- **CLI**: herdr `agent start --kind` 값. `claude`, `codex` 지원. codex 는 `--agent`가 없어 첫 프롬프트로 역할 파일을 읽힌다.
- **탭**: 같은 탭의 팀원은 표의 행 순서대로 왼쪽부터 나란히. 팀장 탭은 팀장이 맨 왼쪽.

```
탭 team-leader                       탭 dev-team
┌────────────────┬────────────────┐  ┌────────────────┬────────────────┐
│ lead (팀장)    │ planner        │  │ developer      │ tester         │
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
