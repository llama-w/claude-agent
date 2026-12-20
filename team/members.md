# 팀원 구성

누가 어떤 CLI와 모델로 도는지 기록하는 **단일 출처**. 팀장이 팀원을 부르기 전에 읽는다.
모델이나 CLI를 바꾸면 이 표를 고치고 `CHANGELOG.md`에 이유를 남긴다.

## 구성

| 역할 | CLI | 모델 | effort | 비고 |
|---|---|---|---|---|
| chief | claude | opus | | 메인 세션 (모델은 세션의 `/model`로 정함) |
| dev | claude | sonnet | | 같은 태스크 FAIL 2회 → opus |
| qa | codex | gpt-5.6-sol | low | 구현(Claude)과 검증(OpenAI)을 다른 회사 모델로 나눈다. codex 를 못 쓰면 Claude `qa`(sonnet) |
| librarian | claude | opus | | 볼트 전용. 볼트 폴더에서 `claude --agent librarian`, 또는 팀장이 서브에이전트로 부른다 |

- **역할**: `~/.claude/agents/<역할>.md`가 역할 정의다.
- **CLI**: `dev`는 `claude`만, `qa`는 `claude`와 `codex`를 지원한다. 부르는 방법은 `chief.md` 「맡기는 방법」에 있다.
- **effort**: codex 호출에만 쓴다. 빈칸이면 CLI 기본값이다. 전역 `~/.codex/config.toml` 은 건드리지 않는다.
