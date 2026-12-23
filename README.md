# claude-agent

Claude Code 를 내 방식대로 쓰기 위한 설정 모음이다. 작업 절차는 [superpowers](https://github.com/obra/superpowers) 플러그인을 쓰고, 이 저장소에는 내 규칙만 둔다.

| 맡는 곳 | 내용 |
|---|---|
| superpowers | 요구사항 정리, 계획, TDD, 디버깅, 서브에이전트 구현 |
| 이 저장소 | 승인과 보고 방식, 코드 규약, QA, 회사 push 규칙, 설명 규칙, 볼트 사서 |

둘이 부딪치면 이 저장소의 규칙이 우선이다. 플러그인 파일은 고치지 않는다.

## 설치

macOS (터미널) — 처음 / 업데이트:
```bash
git clone https://github.com/llama-w/claude-agent.git ~/claude-agent && bash ~/claude-agent/setup.sh
bash ~/claude-agent/setup.sh
```

Windows (PowerShell) — 처음 / 업데이트:
```powershell
git clone https://github.com/llama-w/claude-agent.git $HOME\claude-agent; powershell -ExecutionPolicy Bypass -File $HOME\claude-agent\setup.ps1
powershell -ExecutionPolicy Bypass -File $HOME\claude-agent\setup.ps1
```

PC 마다 한 번, Claude Code 안에서 플러그인을 설치한다:
```text
/plugin marketplace add obra/superpowers-marketplace
/plugin install superpowers@superpowers-marketplace
/plugin marketplace add openai/codex-plugin-cc
/plugin install codex@openai-codex
```

- codex 는 QA 가 쓴다. 터미널에서 `codex login`을 한 번 한다. codex 가 없으면 Claude 가 QA 를 대신한다.
- 미리보기는 `bash setup.sh --dry-run`이다. 커밋 안 된 변경이 있으면 멈춘다. 그대로 설치하려면 `--no-pull`을 붙인다.
- 바뀌는 파일은 `~/.claude/backup-team-<시각>/`에 백업한다. 최근 5개만 남긴다.
- `~/.claude/CLAUDE.md`는 `<!-- agent-team:start/end -->` 사이만 바뀐다.

## 사용

1. Claude 데스크탑 앱의 Code 탭에서 프로젝트 폴더로 세션을 열고 `/chief`를 친다. 터미널에서는 `claude --agent chief`를 실행한다.
2. 할 일을 말한다. 크기에 따라 절차가 달라진다.

| 크기 | 승인 | 구현 | 검증 |
|---|---|---|---|
| 작은 일 (동작이 안 바뀜, 설정값 하나) | 없음 | 지금 세션 | diff 와 테스트 확인 |
| 동작이 바뀌는 일, 태스크 1~2개 | 스펙 | 지금 세션이 TDD 로 | `qa` (codex) |
| 독립된 태스크 3개 이상 | 스펙, 계획 | superpowers 서브에이전트 | 태스크별 검토 + `qa` (codex) |

3. 일 하나가 끝나면 새 세션을 연다. 긴 세션은 쌓인 대화를 매번 다시 읽어 토큰을 많이 쓴다.

- 볼트(Obsidian) 정리는 볼트 폴더에서 `claude --agent librarian`으로 한다. 볼트 규칙은 볼트의 `CLAUDE.md`에 쓴다.
- graphify 는 `/graphify`를 직접 칠 때만 쓴다.

## 구조

```
claude-md-team-block.md   모든 세션에 적용되는 규칙 → ~/.claude/CLAUDE.md
agents/
  chief.md                팀장. 스펙 형식, 보고 방식
  qa.md                   QA. 부르는 방법, 검증 절차
  librarian.md            볼트 사서
skills/
  team/chief/             /chief 명령
  conventions/            코드 규약: 공통, Spring, FastAPI, NestJS
team/
  CHANGELOG.md            바꾼 이유
  scripts/check-scripts.sh  설치 전 스크립트 검사
setup.sh, setup.ps1       업데이트 + 도구 확인 + 설치
install.sh                파일만 설치
export.sh                 이 PC 의 설정을 저장소로 되담기
tests/                    설치 스크립트 테스트
.github/workflows/test.yml  푸시마다 Linux·macOS·Windows 에서 테스트
```

## 무엇을 어디서 고치나

| 바꾸고 싶은 것 | 파일 |
|---|---|
| 코드 스타일 | `skills/conventions/` |
| 절차 예외, 회사 규칙, 설명 방식 | `claude-md-team-block.md` |
| 스펙 형식, 보고 방식 | `agents/chief.md` |
| QA 모델, 검증 절차 | `agents/qa.md` |
| 한 프로젝트만의 규칙 | 그 저장소의 `CLAUDE.md` |

1. 이 저장소에서 고치고 이유를 `team/CHANGELOG.md`에 적는다.
2. `bash tests/setup.test.sh`와 `bash tests/check-scripts.test.sh`를 실행한다. 푸시하면 GitHub Actions 가 Linux·macOS·Windows 에서 같은 테스트를 돌리고, Windows 에서는 `tests/setup.ps1.test.ps1`도 돌린다.
3. `bash install.sh`로 반영하고 새 세션을 연다.

- 같은 문제가 2번 나오면 규칙을 고친다. 미리 길게 쓰지 않는다.
- `~/.claude`를 직접 고쳤으면 `bash export.sh`로 되담는다. 사내 주소가 섞일 수 있으니 커밋 전에 diff 를 확인한다.
- 흐름이 바뀌면 메이저, 규약이나 스크립트만 바뀌면 마이너 버전 태그를 단다. 이전 구조는 태그 `v1`~`v4.1`에 있다.
