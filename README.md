# claude-agent v4

Claude Code 에이전트 팀(팀장·개발자·QA), 볼트 사서와 코드 규약 스킬을 담은 저장소다. 터미널 하나에서 팀장이 팀원을 서브에이전트로 부른다.

**이 저장소가 팀 설정의 유일한 원본이다.** 고칠 때는 여기서 고치고 `setup.sh`(또는 `install.sh`)로 반영한다 (아래 「설정을 고칠 때」).

- v1(태그 `v1`): llama-ja/py 에이전트 8개 + 스킬 11개. 단독 호출형.
- v2: 팀 4역할 + 순환 스크립트 + 언어 무관 규약 1장과 스택별 대응표. (브랜치 `v2` = v2.4 마지막)
- v3: 역할 이름 통일 `chief`·`dev`·`qa`·`librarian`. 역할 파일 이름 = `--agent` 이름 = 슬래시 명령 이름. (v3.2: `planner` 제거, 스펙은 팀장이 쓴다)
- v4: herdr 와 순환 스크립트를 없앴다. 일의 크기(작은 일 / 보통)로 절차를 나누고 `/dev`·`/qa` 를 추가했다. (v4.1: codex 는 `codex-rescue` 플러그인으로만 부른다)

## 구조

```
agents/                 팀 역할 정의 → ~/.claude/agents/
  chief.md              팀장 (메인 세션). 계획, 스펙, 분배, 판정, push
  dev.md                개발자. 브리프 하나를 TDD로 구현하고 커밋한다
  qa.md                 QA. 인수 조건으로 검증만 한다 (코드 수정 금지)
  librarian.md          사서. 볼트(메모) 전용. 노트 정리·연결·검색
team/                   → ~/.claude/team/
  members.md            역할별 CLI(claude/codex)·모델·effort 표
  CHANGELOG.md          역할·스크립트 변경 이유
  scripts/              check-scripts(설치 전 검사), graph-update(코드 그래프 갱신)
skills/team/chief/      /chief 슬래시 명령. 지금 세션을 팀장으로 바꾼다
skills/team/{dev,qa}/    /dev, /qa 슬래시 명령. 지금 세션이 그 팀원을 부른다
skills/conventions/     → ~/.claude/skills/<이름>/ (분류 폴더는 펼쳐서 설치)
  coding-conventions/   공통 원칙 1장 + references/(api, db, error, layered: v1 스킬)
  conventions-spring/   Spring 대응표 + references/(controller, dto, repository: v1 스킬)
  conventions-fastapi/  FastAPI 대응표 + references/(router, schema, sqlalchemy, exception: v1 스킬)
  conventions-nestjs/   NestJS 대응표 (DIDIM 기존 코드 기준)
claude-md-team-block.md ~/.claude/CLAUDE.md 에 넣는 팀 운영 규칙
setup.sh / setup.ps1    설치·업데이트 한 번에 (macOS·Linux·Git Bash / Windows)
install.sh / export.sh  파일 설치 / 이 PC 설정을 저장소로 되담기
```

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

- `setup.sh` 가 하는 일: `git pull --ff-only` → 스크립트 검사 → 도구 확인(git, python, claude, codex) → `install.sh` → 로그인 상태 → 요약 표.
- 커밋 안 된 변경이 있으면 pull 하지 않고 멈춘다. 그대로 설치하려면 `--no-pull`.
- 없는 도구는 설치 명령(macOS `brew`, Windows `winget`)을 보여 주고 `[y/N]` 로 묻는다 (기본 N, `--yes` 면 묻지 않고 설치). 설치 수단이 없거나 실패하면(회사 PC 정책 등) 안내만 하고 계속한다.
- 로그인은 대신하지 않는다. 안 돼 있으면 할 명령(`claude auth login`, `codex login`)만 알려 준다.
- 미리보기: `bash setup.sh --dry-run` (pull·설치 없이 할 일만 출력).
- Windows 에서 git 이 없으면 먼저 `winget install --id Git.Git -e`. `setup.ps1` 은 Git Bash(`git` 설치 경로의 `bin\bash.exe` → PATH 의 bash, WSL bash 제외)로 `setup.sh` 를 같은 옵션으로 돌린다. 실행 정책 때문에 막히면 위처럼 `powershell -ExecutionPolicy Bypass -File setup.ps1` 로 실행한다.
- `install.sh` 만 따로: `DRY_RUN=1 bash install.sh` (미리보기), `bash install.sh`.
  - 바뀌는 기존 파일만 `~/.claude/backup-team-<시각>/`에 백업한다. 바뀐 파일이 없으면 백업 폴더를 만들지 않고, 백업은 최근 5개만 남긴다 (`KEEP_BACKUPS=10` 처럼 바꿈).
  - `~/.claude/CLAUDE.md`의 `<!-- agent-team:start/end -->` 사이만 바뀐다.
  - v1 에이전트(llama-*)와 v1 스킬 11개, v4 에서 없앤 스크립트가 남아 있으면 백업 폴더로 옮긴다.
- 설치 뒤: 새 세션을 열고 프로젝트 폴더에서 `claude --agent chief`를 실행한다 (또는 `/chief`).
- 검증: `bash tests/setup.test.sh`

## 일하는 흐름

1. 프로젝트 폴더에서 `claude --agent chief`로 열거나, 열린 세션에서 `/chief`를 친다.
2. 사용자는 팀장에게 요청한다. 팀장은 일의 크기를 정한다 (애매하면 보통).

| 크기 | 기준 | 스펙 | 구현 | 검증 |
|---|---|---|---|---|
| 작은 일 | 동작이 안 바뀜, 또는 설정값 하나 변경 | 없음 | `dev` | 팀장이 diff 와 테스트 확인 |
| 보통 | 동작이 바뀜 | `.team/specs/<기능>.md`, 사용자 승인 | `dev` | `qa` (기본 codex) |

3. 팀장은 같은 세션 안에서 팀원을 백그라운드 서브에이전트로 부른다. 사용자는 그동안 계속 이야기할 수 있다.
4. QA 가 FAIL 이면 같은 개발자가 이어서 고친다. 2회 FAIL 이면 opus 로 올리고, 수정은 최대 3회다.
5. 최종 결과는 `PASS` / `MAX_ROUNDS` / `SPEC_ISSUE` / `DEV_ESCALATION` 중 하나다.
6. 팀원 하나만 부를 때는 `/dev <할 일>`, `/qa <검증할 것>`을 친다. 지금 세션이 대화 맥락을 정리해 넘긴다.

자세한 절차는 `agents/chief.md` 「일의 크기」와 「맡기는 방법」에 있다.

## 팀원 CLI·모델 바꾸기

1. `team/members.md` 「## 구성」 표의 한 줄만 고친다: `| 역할 | CLI | 모델 | effort | 비고 |`.
   - 예: QA 를 Claude 로 되돌리기 → `| qa | claude | sonnet | | |`.
2. 기본값: 구현은 Claude(`dev` sonnet), 검증은 codex(`qa` `gpt-5.6-sol`/`low`).
3. codex QA 는 codex 플러그인(`codex:codex-rescue`)으로만 부른다. 실패하면 Claude `qa` 가 대신한다.
4. 플러그인은 이 PC 의 `codex` 프로그램을 뒤에서 불러 쓴다. PC 마다 한 번 준비한다: codex 설치, `codex login`, Claude Code 에서 `/plugin marketplace add openai/codex-plugin-cc` 와 `/plugin install codex@openai-codex`. 일할 때 codex 를 직접 켤 필요는 없다.

## 볼트 연결 (사서)

1. 볼트 폴더에서 `claude --agent librarian`을 실행한다. 이 세션은 팀장이 아니고 팀원을 띄우지 않는다.
2. 프로젝트 팀장은 볼트를 직접 고치지 않고 `librarian` 서브에이전트에게 맡긴다.
3. 볼트 규칙(폴더, 노트 형식, 목차 노트)은 볼트의 `CLAUDE.md`에 쓴다. 사서는 그것을 따른다.

## 코드 규약

1. 개발자와 QA는 `coding-conventions`를 먼저 읽는다.
2. 이어서 저장소 스택의 대응표(`conventions-spring` / `conventions-fastapi` / `conventions-nestjs`)를 읽는다.
3. 우선순위: 브리프·스펙 > 저장소 `CLAUDE.md` > 기존 코드 > 규약.
4. 포매팅은 문서가 아니라 저장소의 lint·format 도구가 정한다.
5. 저장소 `CLAUDE.md`에 쓸 스킬을 적어 두면 개발자가 고르지 않아도 된다. 예:
   ```
   ## 코드 규약
   - 스킬: coding-conventions, conventions-nestjs
   - 커밋 전 통과: npm run lint, npm run build, npm test
   ```

## 설정을 고칠 때

1. 이 저장소에서 고친다.
2. 이유를 커밋 메시지와 `team/CHANGELOG.md`에 남긴다.
3. `bash install.sh`로 `~/.claude`에 반영하고 세션을 새로 연다.
4. 새 스킬은 `skills/<분류>/<이름>/SKILL.md`로 넣는다 (규약은 `conventions`, 팀 명령은 `team`). 긴 예시는 `references/`에 둔다 (필요할 때만 읽힌다).
5. 규약은 실전에서 키운다. QA가 같은 지적을 반복하면 대응표에 한 줄 더한다. 미리 길게 쓰지 않는다.
6. 버전 태그: `v1`(llama), `v2.0`~`v2.4`, `v3.0`(역할 이름 변경). 역할·흐름이 바뀌면 메이저(`v4.0`), 규약·스크립트만 바뀌면 마이너(`v3.1`). 브랜치 `v2`는 v2.4에 멈춰 둔다.
7. 이름 규칙: 역할 파일 이름, `--agent` 이름, 슬래시 명령 이름을 같게 짓는다. 별칭을 따로 만들지 않는다.
8. `~/.claude`를 직접 고쳤다면 `bash export.sh`로 되담는다. export는 저장소를 이 PC 설정으로 덮고, 이 PC의 팀 블록(사내 주소 포함 가능)을 그대로 가져온다. 커밋 전에 diff를 확인한다.

## 코드 그래프 (graphify)

1. 처음 한 번 만든다: `FORCE=1 bash team/scripts/graph-update.sh <작업 루트>` (`pip install graphifyy` 필요)
2. 결과는 `<작업 루트>/graphify-out/`에 생긴다: `GRAPH_REPORT.md`(에이전트가 먼저 읽음), `graph.json`, `graph-*.html`(사람이 보는 한글 화면).
3. 노드가 5,000개를 넘으면 `graphify-out/parts.json`으로 HTML을 나눈다. 예: `{"bdp": ["Backend/lx-daejeon-bdp"], "frontend": ["Frontend"]}`
4. 갱신은 팀장이 PASS 뒤 커밋할 때 자동으로 한다. 코드만 분석해서 LLM 토큰은 0이다.
5. 문서(md, 스펙)까지 넣으려면 `/graphify`를 쓴다. 토큰이 든다.
6. `graphify-out/`은 회사 저장소에 커밋하지 않는다 (`.git/info/exclude`).
