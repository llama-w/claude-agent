# 팀 구성 변경 기록

## 2026-12-24 설치 테스트를 GitHub Actions 로 세 OS 에서 실행
- 이유 (사용자 결정): 테스트를 손으로만 돌렸고, `setup.ps1` 은 내용만 검사하고 실행해 보지 않았다.
- 변경: `.github/workflows/test.yml` 이 푸시마다 Linux·macOS·Windows 에서 테스트를 돌린다. `tests/setup.ps1.test.ps1` 은 Windows PowerShell 5.1 로 `setup.ps1` 을 실제로 실행한다. `tests/setup.test.sh` 는 Git Bash 에서도 돌게 고친다. 설치 스크립트는 그대로다.

## 2026-12-24 README 사용법을 데스크탑 앱 기준으로
- 이유 (사용자 결정): herdr 를 뺀 뒤 데스크탑 앱을 기본으로 쓴다. 세션을 항상 앱에서 열기 때문이다.
- 변경: README 「사용」 1번. 터미널 방법은 함께 남긴다. 규칙과 스크립트는 그대로다.

## 2026-12-20 v5.0 절차는 superpowers, 저장소에는 내 규칙만
- 이유 (사용자 결정): 우리 절차의 대부분이 superpowers 와 겹쳤다. 절차의 유지보수를 플러그인에 맡기고, 저장소에는 내 규칙만 둔다. 코드 그래프는 개인 맥에서 쓰는 프로젝트가 없었고 갱신 스크립트도 돌지 않았다.
- 변경: `agents/dev.md`, `skills/team/{dev,qa}`, `team/members.md`, `team/scripts/graph-update.sh`, `graph_update.py` 를 지운다. `chief.md`, `qa.md`, 팀 블록, `/chief` 스킬을 줄인다. graphify 는 `/graphify` 를 직접 칠 때만 쓴다. `conventions-spring` 에 `ServiceImpl`·DTO 이름은 기존 모듈을 따르고 `${}` 는 허용 목록으로 검증한 식별자에만 쓴다는 규칙을 넣는다. `install.sh` 는 설치본에 남은 지운 파일을 백업 폴더로 옮긴다. 새 프로젝트는 구조를 먼저 묻고, 헥사고날 규약은 만들지 않는다.
- 되돌리기: 태그 `v4.1`.

## 2026-12-20 「코드 설명 규칙」을 한국어에 맞게 고침
- 이유 (사용자 결정): ASD-STE100 은 영어 표준이라 단어 수 기준과 주어 규칙이 한국어에 맞지 않았다. 모든 답에 정비 교범 형식을 쓰면 짧은 답도 길어진다.
- 변경: `claude-md-team-block.md` 「코드 설명 규칙」. 길이 기준을 어절로 바꾼다(절차 15, 설명 20. 어림값이며 써 보며 조정). 주어는 바뀌거나 헷갈릴 때만 쓴다. 피동·추측 말투 금지, 명사 풀어 쓰기 예시, 용어 풀이를 더한다. 정비 교범 형식은 작업 결과 보고에만 쓴다.

## 2026-12-20 v4.1 codex 는 codex-rescue 로만 부른다
- 이유 (사용자 결정): 구조를 최대한 단순하게 하고, codex 를 직접 켜거나 명령으로 부르지 않는다.
- 변경: `chief.md` 「맡기는 방법」에서 `codex exec` 경로를 뺀다. rescue 가 실패하거나 프로세스·신호 코드를 검증할 때는 Claude `qa` 를 부른다. README 에 PC 마다 필요한 codex 준비(설치, 로그인, 플러그인)를 적는다.

## 2026-12-20 v4.0 터미널 하나로 일하는 구조, herdr·순환 스크립트 제거
- 이유 (사용자 결정 S1~S5): 사용자는 터미널 하나에서 팀장하고만 이야기한다. `run-cycle.sh` 는 팀원을 매번 새 프로세스로 불러 수정 회차의 맥락이 끊기고 중간 개입이 어려웠다. 파일 몇 개를 지우는 일에도 QA 3회, 약 13분이 걸렸다.
- 변경: 팀장이 같은 세션에서 서브에이전트를 부르는 것을 유일한 방법으로 한다. 일의 크기를 작은 일(QA 생략, 팀장 확인)과 보통(스펙 승인, QA 검증)으로 나눈다. `/dev`·`/qa` 스킬을 추가한다. `_herdr.sh`·`_lock.sh`·`_members.sh`·`ask.sh`·`cycle.sh`·`memo.sh`·`run-cycle.sh`·`spawn.sh` 와 그 테스트를 지운다. `install.sh` 는 설치본에 남은 것을 백업 폴더로 옮긴다. `setup.sh` 의 herdr 확인과 잠금 검사를 없앤다. `members.md` 는 탭 열과 변형 행(`dev-claude`, `qa-claude`, `-b`)을 뺀다. 볼트 작업은 `memo.sh` 대신 `librarian` 서브에이전트에게 맡긴다.
- 되돌리기: 지운 스크립트는 git 기록(`a64cba1`)에 있다.

## 2026-12-15 쓰지 않는 파일 제거 (dispatch.sh, relayout.sh, __pycache__)
- 이유 (사용자 승인): `dispatch.sh`·`relayout.sh` 는 herdr 전용이고 호출하는 스크립트·역할 파일이 없다. `team/scripts/__pycache__` 는 빌드 산출물인데 git 이 추적하고 있었다.
- 변경: 두 스크립트와 `__pycache__` 를 지우고 README 스크립트 목록에서 뺐다. `.gitignore` 에 `__pycache__/`, `*.pyc` 를 추가했다. 아래 과거 기록은 그대로 둔다.

## 2026-12-15 run-cycle.sh 실제 실행 확인, rescue QA 의 한계
- 이유: `codex:codex-rescue` QA 가 샌드박스에서 `ps` 조회가 막힌 채 프로세스 정리 코드를 FAIL 로 판정했다. 맥에서 조회를 막으면 같은 종류의 실패가 났고, 전체 권한 QA 에서는 통과했다.
- 변경: `chief.md` 에 프로세스·신호 코드는 `run-cycle.sh` 로 검증한다는 줄. `run-cycle.sh` 의 codex QA 는 `approval_policy=never`(C1)로 부르고, QA 프롬프트에 브리프 경로를 넣는다.
- 확인: 팀장 세션 백그라운드와 herdr 없는 터미널에서 dev → QA 순환을 각각 끝까지 돌려 PASS. Windows Git Bash 는 아직 안 돌려 봤다.

## 2026-12-15 herdr 없이 도는 순환 run-cycle.sh (기본 순환으로)
- 이유 (사용자 승인 H1, H2a, H3~H5): herdr 밖 순환은 팀장이 서브에이전트를 손으로 왕복시켜 판정·승격·인계 규칙을 매번 기억해야 했고 왕복마다 팀장 컨텍스트를 썼다. `cycle.sh` 는 herdr 패널(`agent prompt`, `/clear`, `/model`)에 묶여 있다. 팀원을 매번 새 비대화형 프로세스로 부르면 패널이 필요 없고, 팀장은 `run_in_background` 로 돌려 결과 한 줄만 받는다.
- 변경: 새 `team/scripts/run-cycle.sh` (입력·리포트·종료 코드·사다리는 `cycle.sh` 와 같고 `/model` 대신 다음 호출의 `--model` 만 바꾼다). 팀원 호출은 claude `-p --agent --model [--effort] --permission-mode acceptEdits --allowedTools "Bash Edit Write Read Grep Glob"`(프롬프트는 stdin), codex `exec -m -c model_reasoning_effort -s <workspace-write|danger-full-access(QA)> --skip-git-repo-check -o`. `codex exec` 에는 `--ask-for-approval` 이 없고 승인 없이 돈다. 자식에게는 `HERDR_ENV` 를 넘기지 않는다. 새로 쓰인 리포트로만 판정하고(낡은 리포트 무시), `STEP_TIMEOUT`·TERM 때 자식을 끝내고 잠금 파일을 지운다. codex 를 못 쓰면 `<역할>-claude` 행으로 대체한다(없으면 DEV_ESCALATION). `member_field` 등 members.md 읽기를 새 `_members.sh` 로 옮겼다(`_herdr.sh` 가 읽는다). 테스트 `tests/run-cycle.test.sh`. `chief.md`·팀 블록·`/chief`·README 는 순환 기본을 `run-cycle.sh` 로 하고 손 왕복은 작은 일이나 지켜볼 때로 줄였다. herdr `cycle.sh`·`ask.sh`·`spawn.sh` 는 동결한다.

## 2026-12-15 팀원 직접 호출 모드와 인계 기록
- 이유 (사용자 결정 D1~D3): 사용자는 평소 팀장과만 이야기하지만, 별도 세션에서 팀원을 직접 부르기도 한다. 역할 파일은 팀장의 브리프를 전제로 해서 직접 부르면 멈추거나 범위를 추측했고, 한 일이 팀장에게 전해지지 않았다.
- 변경: `dev.md`·`qa.md`에 「직접 호출 모드」(빠진 범위만 묻기, 세션마다 새 파일 `.team/handoff-<날짜>-<시각>-<역할>.md`. 직접 호출인지는 입력량이 아니라 리포트 경로·판정 줄 지정 여부로 정한다). 팀 블록 「창구는 하나」를 "기본 창구는 팀장"으로. `chief.md`·`/chief`는 시작할 때 확인 안 된 인계 기록을 먼저 읽는다. 비대화형 실행에는 적용하지 않는다.

## 2026-12-15 setup 실행 중 검사를 잠금 파일로, KEEP_BACKUPS 검증
- 이유 (사용자 승인 1, 2): `ps` 명령줄 파싱은 순환마다 예외가 하나씩 나와 MAX_ROUNDS 에 닿았다. 프로세스 이름 대신 스크립트가 직접 남기는 잠금 파일로 바꾸면 파싱이 필요 없다. 양이 아닌 `KEEP_BACKUPS` 는 백업을 의도와 다르게 지울 수 있어 막는다.
- 변경: 새 `team/scripts/_lock.sh` (`lock_acquire`, `lock_release`, `lock_alive`). `cycle.sh`·`ask.sh` 가 시작할 때 `${CLAUDE_HOME:-~/.claude}/team/run/<스크립트>-<작업 폴더>.<PID>.pid` (같은 이름을 동시에 잡아도 프로세스마다 자기 파일) 를 쓰고 종료·INT·TERM 때 지운다. `setup.sh` 는 `lock_alive` 로 확인하고 `ps` 파싱·`SETUP_PROC_LIST` 를 없앴다. `install.sh` 는 `KEEP_BACKUPS` 가 양의 정수가 아니면 아무것도 하지 않고 오류로 멈춘다. 테스트 `tests/lock.test.sh` 추가.

## 2026-12-15 herdr 밖 QA 는 codex 플러그인(codex:codex-rescue)으로
- 이유 (사용자 결정 A1~A4): codex 플러그인이 설치되어 서브에이전트로 codex 를 부를 수 있다. `codex exec` 를 손으로 조립하는 것보다 호출이 짧고 세션 안 서브에이전트 흐름과 같다. rescue 는 모델·effort 를 지정하지 않으면 전역 기본(gpt-6-astra)으로 돌아서 members.md 값을 넘긴다. `/codex:review` 는 읽기 전용이라 순환 QA 에 못 쓴다.
- 변경: `chief.md` 「herdr 없이 맡기기」 0번에 QA 의 codex-rescue 호출과 실패 시 순서(rescue → codex exec → Claude qa), 4번(검증)도 같은 순서로. 프롬프트에 `--write`("코드 수정 금지" 문구로 래퍼가 읽기 전용으로 바꾸지 않게)와 `--wait`(백그라운드 실행 시 빈 응답이 실패와 구분되지 않아서)를 붙인다. `README.md` 「herdr 없이 쓰기」 4번 갱신. herdr 안 `cycle.sh` 는 그대로.

## 2026-12-15 「코드 설명 규칙」 ASD-STE100 보강, 정비 교범 형식 보고
- 이유 (사용자 결정): 기존 7줄은 원칙만 있고 문장 길이·문단·경고 위치 기준이 없어 설명이 길어졌다. ASD-STE100 의 수치 기준(절차 20단어, 설명 25단어, 문단 6문장)과 정비 교범 보고 형식을 넣어 읽는 순서를 고정한다.
- 변경: `claude-md-team-block.md` 「코드 설명 규칙」에 6줄 추가 (문장 길이, 문단, 명령형, 경고 먼저, 명사 3개 제한, 정비 교범 형식 보고).

## 2026-12-15 팀 블록에 「코드 설명 규칙」 추가
- 이유 (사용자 결정): 코드 설명 규칙이 회사 PC `~/.claude/CLAUDE.md` 에만 있어 PC 마다 달랐다. 팀 블록에 넣어 두 PC 가 `install.sh` 로 같은 규칙을 받게 한다. 주어 생략 금지·동작이 바뀌면 문장 끊기·용어 통일 세 줄은 ASD-STE100 이 영어 표준이라 한국어에서 따로 막아야 해서 넣었다.
- 변경: `claude-md-team-block.md` 끝에 「코드 설명 규칙 (모든 프로젝트)」 절. 팀 블록 **밖**에 같은 절이 있던 PC 는 `install.sh` 뒤 그 절을 지운다 (중복 방지).

## 2026-12-15 v3.2 기획자(planner) 제거, 스펙은 팀장이 쓴다
- 이유 (사용자 결정): 팀 흐름이 느리다. 팀장이 과제를 쓰고 → 기획자(opus)가 스펙을 쓰고 → 팀장이 다시 검토·수정하느라 같은 맥락을 두 번 읽었다. 스펙 논의는 어차피 팀장과 사용자가 계속 하므로 팀장이 처음부터 쓴다.
- 변경:
  - `agents/planner.md` 삭제. 스펙 작성 규칙(경로·`초안 (승인 필요)`·Given/When/Then·「외부에 보이는 변경 목록」·「결정 사항」·「문서 이탈」·자체 점검)은 `chief.md` 「기획」으로 옮김
  - `members.md`: planner 행 삭제, 팀장 탭은 팀장 혼자
  - 팀 블록·README·`/chief` 스킬·`dispatch.sh` 사용법에서 planner 제거
  - `install.sh`: planner 를 예전 에이전트 목록에 넣어, 이미 설치된 `~/.claude/agents/planner.md` 는 백업 폴더로 옮긴다
- 떠 있는 `<라벨>-planner` 패널은 닫는다.

## 2026-12-09 codex QA 는 승인 없이 실행
- 이유 (사용자 결정): codex 기본 승인 정책이 명령마다 승인을 물어 `cycle.sh` 의 QA 가 `blocked` 로 멈췄다(Tastile iOS 검증 중 `sh front/scripts/test.sh`). iOS 빌드는 DerivedData·시뮬레이터 등 저장소 밖에 쓰므로 sandbox 제한도 둘 수 없다.
- 변경: `_herdr.sh` `launch_args` 에서 역할 정의가 qa 인 codex 행(qa, qa-b)에 `--ask-for-approval never --sandbox danger-full-access` 를 붙인다. dev 의 codex 행은 그대로(승인 정책 기본값). 코드 수정 금지는 qa 역할 규칙으로 지킨다.

## 2026-12-09 명령 하나로 설치·업데이트 (setup.sh / setup.ps1)
- 이유 (사용자 결정, 스펙 `.team/specs/setup.md` 결정 1~4): PC 마다 pull → 도구 확인 → `install.sh` → 로그인 확인을 손으로 하다 보니 빠뜨리거나, `cycle.sh` 가 도는 중에 설치본을 덮을 위험이 있었다. 백업 폴더도 실행할 때마다 쌓였다.
- 변경:
  - 저장소 `setup.sh` 추가: 커밋 안 된 변경이 있으면 pull 하지 않고 멈춤(`--no-pull`), `git pull --ff-only`(새 커밋이면 새 setup.sh 로 다시 실행), 스크립트 검사, `cycle.sh`/`ask.sh` 실행 중이면 멈춤, 도구(git, python, claude, herdr, codex) 확인 후 `brew`/`winget` 설치를 `[y/N]` 로 물음(기본 N, `--yes`, 수단 없거나 실패하면 안내만), `install.sh`, 로그인 상태(`claude auth status`, `codex login status`), 요약 표. `--dry-run` 은 pull·설치 없이 할 일만.
  - 저장소 `setup.ps1` 추가: Git Bash 를 git 설치 경로 `bin\bash.exe` → PATH bash(WSL 제외) 순서로 찾고, 없으면 `winget install Git.Git` 을 물음. setup.sh 종료 코드를 그대로 돌려줌.
  - `install.sh`: 도구 목록에 codex. `~/.claude/CLAUDE.md` 는 내용이 바뀔 때만 백업·교체 (바뀐 파일이 없으면 백업 폴더를 만들지 않음). `backup-team-*` 는 최근 `KEEP_BACKUPS`(기본 5)개만 남김.
  - 심볼릭 링크 설치는 쓰지 않는다 (복사 + setup 한 번 실행).
  - 검증: 저장소 `tests/setup.test.sh` (임시 origin/clone, 가짜 brew·claude·codex, `SETUP_PROC_LIST` 로 프로세스 목록 주입).

## 2026-12-09 팀원마다 CLI·모델·effort 선택, 기본 QA = codex, QA 「처음 보는 사람」 검증
- 이유 (사용자 결정, 스펙 `.team/specs/member-cli.md` 결정 1~5):
  - 구현(Claude)과 검증(OpenAI)을 다른 회사 모델로 나눠, 같은 모델이 같은 맹점으로 구현과 검증을 통과시키는 일을 줄인다. 기본 QA 를 codex `gpt-5.6-sol`/effort `low` 로 바꾼다.
  - 어느 역할이든 `members.md` 한 줄로 claude ↔ codex 를 옮길 수 있게 한다 (herdr 안과 밖 모두). 전에는 codex 에 effort 를 줄 수 없었고, `/clear` 뒤 codex 가 역할을 잊었고, 개발자 승격(`/model opus`)이 codex 패널에도 갔고, herdr 밖에서 codex 팀원을 부를 길이 없었다.
  - dev 가 codex 일 때 막히면 같은 모델을 올리는 대신 Claude 개발자에게 넘긴다 (FAIL 2회 → `dev-claude` sonnet, 또 FAIL → opus).
  - QA 가 개발자 리포트의 설명을 따라가며 결함을 "알려진 한계"로 넘기는 일을 막는다: 코드 먼저, 엣지 케이스 점검표, 변이 확인.
- 변경:
  - `members.md`: `effort` 열 추가 (빈칸 = CLI 기본값). `qa`·`qa-b` = codex `gpt-5.6-sol`/`low`. 새 행 `dev-claude`, `qa-claude` (claude sonnet, 필요할 때만). 접미사 행은 같은 역할 정의를 쓴다.
  - `scripts/_herdr.sh`: `member_field`(표 읽기, spawn·cycle 의 awk 중복을 모음), `role_prompt`, `launch_args`(codex `-m <모델> -c model_reasoning_effort=<e>`, claude `--agent <역할> --model <모델> --effort <e>`), `reset_agent` 는 codex 면 `/new` 뒤 역할 프롬프트를 다시 보낸다.
  - `scripts/spawn.sh`: effort 전달. 인자 없이 돌리면 접미사 행(`dev-b`, `dev-claude`, `qa-claude`, `qa-b`)은 띄우지 않는다 (필요할 때 `spawn.sh <역할>` 또는 `cycle.sh` 가 띄운다).
  - `scripts/cycle.sh`: 위 사다리. codex 패널에는 `/model` 을 보내지 않는다. dev 가 codex 면 최대 수정 횟수 기본값 4. 넘길 때 브리프·마지막 QA 보고서·커밋 범위·dev-report 경로를 담는다. 끝나면 쓴 패널 모두 비운다. `POLL`/`SETTLE` 로 대기 간격 조절.
  - `agents/chief.md` 「herdr 없이 맡기기」: members.md 의 cli 를 보고 claude 면 서브에이전트, codex 면 `codex exec` 로 부른다.
  - `agents/qa.md`: 절차 순서(스펙·코드 → 가설 → 리포트), 엣지 케이스 점검표, 변이 확인, 보고서 필수 「경계·예외 입력」 표.
  - 검증: 저장소 `tests/member-cli.test.sh` (가짜 herdr).

## 2026-12-03 셸 스크립트 회귀 검사 추가 (`$변수` 뒤 한글)
- 이유: `cycle.sh:99` 의 `$round회차` 가 두 번 재발했다 (아래 항목). 사람 눈으로는 다시 들어와도 못 잡으니 설치 전에 기계로 막는다.
- 변경: `scripts/check-scripts.sh` 추가 (`$이름` 바로 뒤 ASCII 아닌 바이트가 붙은 줄을 `파일:줄: 내용` 으로 stderr 에 내고 exit 1, `${이름}`·`$1`·`$?`·주석 줄은 통과, 인자 없으면 자기 폴더의 `*.sh`). `install.sh` 는 2) 팀 파일 설치 전에 검사하고 실패하면 아무것도 설치하지 않고 끝낸다 (`SKIP_CHECK=1` 이면 건너뜀, `DRY_RUN=1` 에서도 검사). 저장소 `tests/check-scripts.test.sh` 로 검증.

## 2026-12-03 cycle.sh `$round회차` unbound variable 재발
- 이유: v3.x 재설치로 2026-11-14에 고친 줄이 원본 저장소(`team/scripts/cycle.sh:99`, `log "QA $round회차: ..."`)에서 다시 들어왔다. macOS bash는 변수 이름 뒤 한글 바이트를 이름에 붙여 읽어 `set -u`에서 죽는다. QA PASS 직후 판정 로그 줄에서 종료해 PASS 출력이 안 나왔다.
- 변경: `scripts/cycle.sh:99` → `${round}회차`. 설치본과 원본 저장소 모두 반영. 스크립트 전체에서 `$변수` 바로 뒤에 한글이 붙는 줄은 이 줄 하나뿐이었다.

## 2026-11-09 볼트 작업은 memo 워크스페이스로
- 이유: 프로젝트 팀장이 볼트를 직접 고치면 볼트 `CLAUDE.md`(사서 규칙, 폴더 구조, `홈.md` 갱신)가 자동 로드되지 않아 빠뜨리기 쉽고, 프로젝트 세션 컨텍스트도 차지한다. 사용자가 herdr `memo` 워크스페이스(볼트 폴더에서 claude)를 만들었다.
- 변경: `scripts/memo.sh` 추가 (라벨이 `memo`인 워크스페이스의 claude 패널을 찾아 요청을 보내기만 함, 대기 없음). `CLAUDE.md` 팀 블록에 "볼트 작업은 memo 로 넘긴다" 규칙 추가.

## 2026-11-09 같은 태스크 2회 FAIL이면 개발자를 opus로, macOS 호환
- 이유: 사용자 결정. 개발자는 sonnet이 기본이지만, 한 태스크에서 두 번 실패하면 모델 한계일 가능성이 커서 그 태스크만 올린다 (전부 opus는 사용량 부담).
  또 개인 맥(macOS)에 키트를 설치해 보니 `cycle.sh`가 CRLF 줄바꿈이라 bash가 못 읽었고, `mtime()`이 GNU `stat -c`만 써서 macOS에서는 항상 0이 되어 완료를 감지하지 못했다.
- 변경 (`scripts/cycle.sh`):
  - FAIL이 `ESCALATE_AFTER`(기본 2)회 쌓이면 다음 수정 전에 개발자 패널에 `/model ESCALATE_MODEL`(기본 opus)을 보낸다. 순환이 끝나면(성공·실패 무관, `trap EXIT`) `members.md`의 원래 모델로 되돌린다
  - `mtime()`: `stat -c %Y` 실패 시 `stat -f %m`(macOS)
  - 줄바꿈을 LF로 통일 (Git Bash도 LF를 읽는다). 키트 파일은 LF로 유지한다

## 2026-11-09 팀을 워크스페이스 단위로 분리
- 이유: didim·forest 두 프로젝트를 herdr 워크스페이스로 나눠 동시에 운영하는데, herdr 에이전트 이름이 전역이라 forest 의 spawn.sh 가 didim 의 developer/tester 를 "이미 실행 중"으로 보고 건너뛰었다. 그대로 두면 forest 일이 didim 폴더에서 처리된다.
- 변경: 에이전트 이름을 `<워크스페이스 라벨>-<역할>` 로 짓고(spawn.sh), 역할을 부를 때는 현재 워크스페이스 안에서 찾은 패널 ID 로 부른다(_herdr.sh `agent_pane`, dispatch.sh.new, relayout.sh). 예전 맨 이름(`developer`)도 같은 워크스페이스 안이면 찾으므로 didim 팀은 그대로 동작한다.
- 워크스페이스 w2 라벨 `back` → `daejeon-forest`.
- 교체 완료(09:55): `dispatch.sh.new`·`cycle.sh.new` 가 본 파일로 들어갔다. 이제 dispatch/cycle 도 워크스페이스 안에서만 역할을 찾는다.

## 2026-11-09 기획자 모델 sonnet → opus
- 이유: 사용자 결정. 기획은 스펙 정합성·쟁점 판단이 많아 팀장과 같은 급으로 올림 (개발자·테스터는 sonnet 유지).
- 변경: `members.md` planner 행, `agents/planner.md` frontmatter. 이미 떠 있는 기획자 패널은 `/model opus` 로 바꾸거나 다시 띄운다.

## 2026-11-09 Git Bash 경로 변환 차단
- 이유: `herdr agent prompt <기획자> "/model opus"` 를 Git Bash 에서 보내자 MSYS 가 `/model` 을 `C:/Program Files/Git/model` 로 바꿔 보냈다. 프롬프트 안의 `/...` 인자도 같은 일을 겪을 수 있다.
- 변경: `_herdr.sh` 에 `export MSYS_NO_PATHCONV=1`.

## 2026-11-09 cycle.sh 완료 판정을 herdr 대기에서 리포트 파일로
- 이유: didim 의 테스트 기대값 수정 순환에서 개발자가 10:53 에 `STATUS: DONE` 을 쓰고 idle 이 됐는데 `dispatch.sh`의 `herdr agent prompt --wait` 가 완료 신호를 놓쳐 약 30분 멈췄다. 같은 날 첫 알림 순환에서도 비슷한 일이 있었고, forest 의 `dispatch.sh planner` 두 건도 기획자가 idle 인데 대기 중이다.
  또 멈춘 순환을 이어 갈 때 `SKIP_DEV=1` 만으로는 BASE 가 현재 HEAD(이미 개발자 커밋)로 잡혀 검증 범위가 비었다.
- 변경 (`scripts/cycle.sh`):
  - `dispatch.sh` 대신 내부 `ask()` 사용: 프롬프트를 `--wait` 없이 보내고, 15초마다 "리포트 파일이 새로 쓰였고(mtime) 판정 줄(STATUS/VERDICT)이 있고 에이전트가 working 이 아님"을 확인해 완료로 본다.
  - 에이전트가 쉬는데 리포트가 `IDLE_GRACE`(기본 300초) 동안 안 써지거나, 한 단계가 `STEP_TIMEOUT`(기본 10800초)을 넘으면 `DEV_ESCALATION`(종료 코드 4)으로 끝낸다. 조용히 멈추지 않는다.
  - `BASE=<시작 커밋>` 환경변수로 검증 범위 시작점을 줄 수 있다 (`SKIP_DEV=1` 과 함께 이어 돌릴 때).
- 교체 방법: 실행 중인 cycle.sh 가 없는 것을 확인(Win32_Process)하고 `cycle.sh.new` 를 rename 으로 교체.
- 남은 일: `dispatch.sh`(기획자 의뢰용)도 같은 `--wait` 문제가 있다. forest 의 `dispatch.sh planner` 대기가 끝난 뒤 같은 방식으로 고친다. 그 전까지 dispatch.sh 는 건드리지 않는다.
- 운영 메모: Claude Code 의 백그라운드 작업 중지(TaskStop)는 바깥 셸만 끄고 안쪽 `cycle.sh`/`dispatch.sh` 는 남을 수 있다. 끊은 뒤 프로세스 목록을 확인한다.

## 2026-11-09 설치 키트(agent-team-kit) 추가
- 이유: 다른 PC·프로젝트에서도 같은 팀 설정을 sh 한 번으로 깔고 싶다는 사용자 요청.
- 변경: 볼트 `E:\memo\.agent-team-kit\`에 agents 4개·team 파일·CLAUDE.md 팀 블록과 `install.sh`(설치, 백업, 블록 교체, herdr 연동), `export.sh`(이 PC → 키트 갱신)를 둠. 역할·스크립트를 고치면 `export.sh`를 돌린다.

## 2026-11-09 ask.sh 추가 (기획자 의뢰도 리포트 파일로 완료 판정)
- 이유: `dispatch.sh`의 `herdr --wait`가 기획자 완료를 놓쳐 forest 기획 의뢰 4건이 끝난 뒤에도 대기로 남았다(cycle.sh 와 같은 문제). 밤새 무인으로 기획 의뢰를 이어 돌리려면 확실한 완료 판정이 필요.
- 변경: `scripts/ask.sh <역할> <리포트> <STATUS|VERDICT> "<프롬프트>"` — cycle.sh 의 ask() 와 같은 방식(리포트 mtime + 판정 줄 + working 아님). dispatch.sh 는 그대로 둠(대화형 확인용).

## 2026-11-18 병렬 개발·테스트 쌍 (developer-b / tester-b)
- 이유: forest 감리 보안 조치(모듈 9개, 조치 182건)를 개발자 둘·테스터 둘로 나눠 병렬로 처리하라는 사용자 요청. 모듈이 저장소마다 따로라 쌍끼리 파일이 겹치지 않는다.
- 변경:
  - `members.md`: `developer-b`, `tester-b` 행 추가(탭 `dev-team-b`). 필요할 때만 `spawn.sh developer-b tester-b` 로 띄운다.
  - `scripts/spawn.sh`: 역할 이름의 `-접미사`를 떼고 같은 역할 정의(`--agent developer`)로 띄운다.
  - `scripts/cycle.sh`: `DEV_ROLE`/`TEST_ROLE` 환경변수로 쌍을 고른다(기본 developer/tester).
- 교체 방법: 실행 중인 cycle.sh·spawn.sh 가 없는 것을 확인하고 `.new` 를 rename 으로 교체.
- `scripts/_herdr.sh`: 새 탭 패널이 홈 폴더에서 떠서 폴더 신뢰 확인에 막혔다(`--cwd /c/...` 를 herdr 가 못 읽음). `cygpath -m` 으로 `C:/...` 형태로 넘긴다.

- 2026-11-27 spawn.sh: 새 탭을 `--workspace "$HERDR_WORKSPACE_ID"` 로 만든다. 지정하지 않으면 포커스된 다른 워크스페이스(w1)에 dev-team-b 가 생겨 agent_pane 이 못 찾았다(DEV_ESCALATION developer-b 없음).

## 2026-12-02 팀장 직접 구현 금지 명시, 기획자 1회 작성, 팀원 대화 자동 비우기
- 이유: 팀장 세션이 `--agent lead` 없이 떠서 lead.md 규칙("직접 구현하지 않는다")을 읽지 못해, 코드 수정을 직접 처리한 일이 있었다. 기획자는 초안만 쓰고 논의는 팀장·사용자가 하는 편이 빠르다는 사용자 판단. 팀원 컨텍스트가 계속 쌓이는 문제.
- 변경:
  - `~/.claude/CLAUDE.md` 팀 블록: 팀장은 저장소 소스 코드를 직접 고치지 않음, 직접 해도 되는 일 목록, 애매하면 사용자에게 물음. 기획자 1회 작성. 팀원 대화 비우기.
  - `agents/lead.md`: 위 규칙 반영, 기획 의뢰는 `ask.sh planner`.
  - `agents/planner.md`: 과제 하나에 문서 한 번, 완료 표시 필수.
  - `scripts/_herdr.sh`: `ensure_agent`(없으면 spawn 후 준비 대기), `reset_agent`(`/clear` 후 이름 복구), `close_agent`(패널 닫기). `KEEP_SESSIONS=1` 비우지 않음, `CLOSE_SESSIONS=1` 패널 닫기.
  - `scripts/cycle.sh`·`ask.sh`: 시작할 때 `ensure_agent`, 끝날 때(성공·실패 모두) `reset_agent`. `dispatch.sh`: `ensure_agent`(대화형이라 비우지 않음).
  - `scripts/spawn.sh`: claude 시작이 느려 herdr 가 `agent_not_ready` 로 끝나도 실패로 보지 않고 준비될 때까지 기다림.
- 백업: `scripts/*.bak-20261202` (_herdr.sh, cycle.sh, ask.sh).

## 2026-12-02 키트 병합 (맥 쪽 변경 + 회사 PC 쪽 변경)
- 이유: 11-09 저녁 맥에서 키트를 고친 뒤(2회 FAIL 시 opus, macOS stat, memo.sh) 회사 PC(`~/.claude`)에 설치하지 않은 채 회사 PC에서 따로 고쳐(ask.sh, 병렬 쌍, 팀원 자동 띄우기·비우기, 팀장 직접 구현 금지) 둘이 갈라졌다. `export.sh`를 그대로 돌리면 맥 쪽 변경이 지워진다.
- 변경: 회사 PC 설정을 기준으로 키트를 갱신하고, 맥 쪽 변경을 다시 얹었다.
  - `scripts/cycle.sh`: opus 올림을 `DEV_ROLE` 기준으로 바꿈(병렬 쌍 developer-b 도 적용). 끝날 때 `trap`이 모델을 되돌린 뒤 대화를 비운다. `mtime()`은 macOS `stat -f %m` 대체 유지
  - `scripts/memo.sh`: 키트에 그대로 둠 (회사 PC에는 아직 없음)
  - `claude-md-team-block.md`: 회사 PC 블록 + memo 워크스페이스 규칙. 출처 경로는 드라이브 문자가 PC마다 달라 둘 다 적음
  - 모든 파일 LF 로 통일 (회사 PC 원본은 CRLF)
- 백업: 볼트 `.agent-team-kit-backup-20261202/`
- 남은 일: 회사 PC `~/.claude`에는 opus 올림·memo.sh가 아직 없다. 실행 중인 cycle.sh 가 없을 때 `install.sh`로 맞춘다.
- 2026-12-02 추가: 회사 PC에 병합 키트를 설치했다(백업 `~/.claude/backup-team-20261202-094724`). 회사 PC `~/.claude/CLAUDE.md` 팀 블록에서는 memo 워크스페이스 규칙을 뺐다(사용자 결정, 맥 전용). 그래서 회사 PC에서 `export.sh`를 돌리면 키트 블록에서도 그 줄이 빠지니 다시 넣는다.

## 2026-12-02 llama 에이전트 정리, 코드 규약 스킬, 팀장 설명 규칙
- 이유: llama-ja/py 에이전트 8개(약 4,400줄)가 우리 팀(planner·developer·tester)과 역할이 겹치고, 자체 흐름(설계 문서 위치·보고 형식)이 스펙→브리프→cycle.sh 흐름과 부딪쳤다. 남길 가치는 "코드를 어떻게 짜는가"뿐이었다. DIDIM(NestJS)에 맞는 규약은 아예 없었다. 또 사용자 설명 규칙(ASD-STE100)이 이 PC 전역 CLAUDE.md 에만 있어 키트로 따라가지 않았다.
- 변경:
  - `agents/llama-*.md` 8개 삭제 (백업 `~/.claude/backup-llama-20261202/`, claude-agent 저장소 태그 `v1`)
  - 스킬 4개 추가: `coding-conventions`(언어 무관 공통 원칙 1장), `conventions-spring`, `conventions-fastapi`, `conventions-nestjs`(DIDIM 기존 코드에서 뽑음). 우선순위: 브리프·스펙 > 저장소 CLAUDE.md > 기존 코드 > 규약. 포매팅은 lint·format 도구에 맡긴다
  - 기존 스킬 11개는 세부 예시 자료로 그대로 둔다
  - `agents/developer.md`: 시작 전 공통 규약 + 스택 대응표를 읽는다. 규약을 근거로 기존 코드를 고치지 않는다
  - `agents/tester.md`: 규약의 검증 관점(보안·성능·스타일·로직)으로 새 코드를 본다. 스타일 위반은 기본 Minor, 외부에 보이는 응답·에러 모양 불일치는 Important
  - `agents/lead.md`: 사용자 설명은 ASD-STE100 (한 문장 한 동작, 번호 절차, `파일명:메서드명`, 비유는 요청 시만, 낯선 프레임워크는 대응표)

## 2026-12-02 v2 정리: 저장소가 원본, v1 스킬은 references 로, harness 끔
- 이유: "최신 에이전트만 남기고 계속 키운다"는 사용자 결정. v1 스킬 11개는 따로 자동 호출되어 새 규약과 부딪쳤다(예: controller-pattern 은 응답 래핑, NestJS 대응표는 래핑 안 함). harness 플러그인 에이전트 4개는 팀 역할과 겹쳤다. 설치 키트(볼트)와 `~/.claude`가 갈라진 일이 있어 원본을 하나로 정한다.
- 변경:
  - v1 스킬 11개를 `skills/conventions/<대응표>/references/*.md`로 옮겼다 (frontmatter 제거, 대응표에서 링크). 자동 호출 대상에서 빠진다
  - `install.sh`: v1 에이전트(llama-*)와 v1 스킬 디렉터리가 남아 있으면 백업 폴더로 옮긴다
  - `claude-md-team-block.md`: 출처를 이 저장소로
  - harness 플러그인(`harness@team-harness`)을 settings.json 에서 끔 (설치는 남김, 필요하면 다시 켬)
  - 볼트 `.agent-team-kit`는 이 저장소를 가리키는 안내만 남긴다
- 버전: 태그 `v1` = llama, 태그 `v2.0` = 이 구성 (브랜치 이름과 겹치지 않게 `v2`가 아니라 `v2.0`). main 과 v2 브랜치는 같은 커밋.

## 2026-12-02 v2.1 사용자 방식 반영 (노트·프로젝트 메모리 → 역할 정의)
- 이유: 두 달간 정한 방식이 노트(「AI 에이전트에게 일 시키는 나의 방식」)와 프로젝트별 메모리에만 있고 역할 정의로 옮겨지지 않은 것이 있었다. 문제가 터졌을 때만 옮겼기 때문이다. v1→v2 전환 때 graphify 우선 탐색(v1 커밋 ddf3f87)도 빠졌다.
- 변경:
  - `lead.md`: 지정 문서가 기준·「문서 이탈」 보고(노트 12), 완료 보고 ✅/🔶/❌(노트 15), PASS 뒤 `git status` 확인·작업 루트가 git 이 아니면 팀장이 하위 저장소에서 커밋(didim 메모리), 회사 저장소 push 전 알림·MR 금지 명시, graphify 우선, **규칙이 생기면 범위를 갈라 공통이면 이 저장소에 반영 제안**
  - `planner.md`: 지정 문서 기준·「문서 이탈」 절, 「외부에 보이는 변경 목록」(노트 13), graphify 우선
  - `developer.md`: "테스트 커밋 금지" 저장소면 테스트 커밋 안 함(노트 14), graphify 우선
  - `tester.md`: 외부에 보이는 변경이 있으면 변경 전(worktree)·후 응답 비교, 목록 밖 차이는 Important(노트 13). 인수 조건 표에 🔶 추가(노트 15)
  - `coding-conventions`: 외부 API 응답 중계는 원본 그대로(zeta-forest-address 메모리)
- 반영하지 않은 것 (프로젝트 고유, 그 프로젝트 메모리에 둠): Forest 응답 래퍼 `ResponseDto<T>`, llm-wiki·obsidian 위키 스키마, 한국어 응답(이미 기본)

## 2026-12-02 v2.2 코드 그래프 자동 갱신
- 이유: v2.1에서 "graphify 리포트가 있으면 먼저 읽는다"를 넣었지만 갱신 규칙이 없어 그래프가 낡을 수 있었다. 사용자는 갱신 비용을 걱정했다. 측정해 보니 코드만 AST로 분석하면 LLM 토큰 0, DIDIM 791개 파일 약 1분(캐시 적중 8%라 매번 거의 전체 분석), 결과 18MB.
- 변경:
  - `scripts/graph_update.py` + `graph-update.sh`: 코드만 분석, `GRAPH_REPORT.md`·`graph.json` 갱신, HTML 은 한글 화면(검색·노드 정보·묶음)과 "폴더 · 핵심 노드" 묶음 이름. 5,000 노드를 넘으면 `parts.json` 기준(없으면 최상위 폴더별)으로 나눈다. `graphify-out/`이 없는 프로젝트에서는 아무것도 하지 않는다
  - `lead.md`: PASS 뒤 커밋하면 그래프 갱신(백그라운드). 문서까지 넣는 `/graphify`는 토큰이 드니 사용자에게 먼저 묻는다
  - `install.sh`/`export.sh`: `team/scripts/*.py`도 설치·되담기

## 2026-12-02 v2.3 프로젝트 온보딩 절차
- 이유: 물려받은 코드베이스를 파악할 때 그래프의 효과가 가장 크다는 결론. "이 프로젝트 파악해 줘" 한마디로 같은 순서를 밟게 한다. 첫 적용은 daejeon-forest.
- 변경: `lead.md`에 온보딩 5단계 (코드 그래프 → 구조 설명 → 규약 대응표 비교 → 문서 포함 여부 질문 → 빈 저장소는 생략)
- 2026-12-02 추가 (forest 첫 적용): `graph_update.py`는 `parts.json`이 있으면 거기 적힌 폴더의 코드만 분석한다 (forest `back/.team`에 코드 1,547개가 있어 섞였다). 그래프는 여러 저장소를 묶는 상위 폴더(예: daejeon-forest)에 두고, 팀 작업 루트(예: back/)에서는 상위 폴더의 `graphify-out/`을 찾는다.
- 2026-12-02 수정 (forest 백엔드만으로 줄인 뒤 발견): graphify 캐시에서 온 파일은 `extract(root=)`를 주지 않으면 경로가 공통 상위 폴더 기준으로 잘려(`back/proxy/src/...` → `proxy/src/...`) 모듈별 HTML 이 비었다. `root`를 넘긴다. 또 `to_json`이 노드가 줄어드는 덮어쓰기를 거부해 `graph.json`이 갱신되지 않았다. 매번 전체를 새로 만드므로 `force=True`. 캐시 99%여도 그래프 계산·HTML 때문에 forest 백엔드(1,611개)는 약 3분.

## 2026-12-03 v2.4 사서(librarian) 역할
- 이유: herdr 안이면 메인 세션이 무조건 팀장이 되는 규칙 때문에, `memo` 워크스페이스(볼트)에서도 팀장으로 열려 `spawn.sh`로 개발자·테스터까지 띄웠다. 볼트는 코드 저장소가 아니라 팀이 필요 없다. 또 `memo.sh`는 요청을 보내기만 하고, 받는 쪽 역할 정의가 없었다(볼트 `CLAUDE.md`에만 의존).
- 변경:
  - `agents/librarian.md` 추가: 볼트 전용 메인 세션. 볼트 `CLAUDE.md`를 기준으로 정리·연결·검색, `[<프로젝트> 팀장 요청]` 처리. 팀원 spawn·cycle 금지, 볼트 밖 저장소 수정 금지. 볼트별 규칙은 역할 파일에 넣지 않는다(다른 사람 볼트에서도 쓰도록). 모델 opus
  - `claude-md-team-block.md`: herdr→팀장 규칙에 예외(`--agent librarian` 세션은 사서, 팀 규칙 미적용)
  - `members.md`: `## 볼트` 표에 librarian (spawn.sh 가 읽는 `## 구성` 표 밖이라 자동으로 뜨지 않는다)
  - `install.sh`/`export.sh`: librarian.md 설치·되담기. `memo.sh`: 안내 문구에 `claude --agent librarian`

## 2026-12-03 v3.0 역할 이름 통일 (chief·planner·dev·qa·librarian)
- 이유: herdr 없이도 `/chief` 같은 슬래시 명령으로 역할을 부르려 한다. 명령 이름과 역할 파일·`--agent` 이름이 다르면 헷갈리므로 하나로 맞춘다. 사용자 결정: 팀장은 `chief`, 개발자는 `dev`, 테스터는 개발자에게 익숙한 `qa`.
- 변경:
  - `agents/lead.md`→`chief.md`, `developer.md`→`dev.md`, `tester.md`→`qa.md` (frontmatter `name` 포함). 문서의 "테스터"는 "QA"로
  - `members.md` 역할 이름, 병렬 쌍 `dev-b`/`qa-b`. 탭 이름(`team-leader`, `dev-team`)은 그대로
  - `spawn.sh`(chief 행으로 팀장 탭 찾기), `cycle.sh`(기본 `DEV_ROLE=dev`, `TEST_ROLE=qa`), `relayout.sh`, `dispatch.sh` 사용법
  - `_herdr.sh` `agent_pane`: v3.0 이전 이름(`<라벨>-developer`/`-tester`)으로 이미 떠 있는 패널도 찾는다. `reset_agent`가 끝날 때 새 이름으로 바꾸므로 한 번 돌면 옮겨진다
  - `install.sh`: 예전 `lead/developer/tester.md`는 백업 폴더로 옮긴다 (두 이름이 같이 남지 않게)
  - README 버전 규칙: 브랜치 `v2`는 v2.4에 멈춤, 이름 규칙(파일 = `--agent` = 슬래시 명령) 추가

## 2026-12-03 v3.1 herdr 없이 쓰기 (/chief, 서브에이전트 순환)
- 이유: 팀장의 분배 수단이 herdr 패널 스크립트(spawn·cycle·ask)뿐이라 herdr 밖에서는 팀 방식으로 일할 수 없었다. 사용자는 herdr 를 띄우는 도구 중 하나로 보고, 어디서든 `/chief`로 같은 방식을 쓰려 한다. 나중에 플러그인으로 공개할 때도 herdr 가 필수가 아니어야 한다.
- 변경:
  - `chief.md` 「herdr 없이 맡기기」: `HERDR_ENV`가 없으면 planner·dev·qa 를 Agent 도구 서브에이전트로 부르고, 개발자 ⇄ QA 왕복을 팀장이 직접 돌린다. 판정 줄·리포트 파일·최대 3회·2회 FAIL 시 opus·최종 결과 코드는 `cycle.sh`와 같다
  - `skills/team/chief/SKILL.md`: `/chief` (사용자가 칠 때만, `disable-model-invocation`). chief.md 를 읽고 모드(herdr / 서브에이전트)를 알린다
  - 팀 블록: herdr 밖에서는 `/chief`·`--agent chief`로 연 세션만 팀장
  - README 「herdr 없이 쓰기」
- 다른 역할의 슬래시 명령(`/dev`, `/qa` 등)은 만들지 않았다. 직접 부를 일이 생기면 그때 만든다.
- 다음: 플러그인·마켓플레이스로 공개 (v4.0). 팀 블록을 CLAUDE.md 대신 역할·스킬·hook 으로 옮기고, 스크립트 경로를 `${CLAUDE_PLUGIN_ROOT}` 기준으로 바꿔야 한다.

## 2026-12-03 v3.1.1 예전 이름 별칭 제거
- 이유: 사용자 결정. 별칭으로 두 이름을 계속 받지 말고, 예전 이름이 남은 곳을 전부 새 이름으로 바꾼다.
- 바꾼 곳 (이 PC): `install.sh`로 전역 `CLAUDE.md` 팀 블록·`~/.claude/agents` 갱신(예전 `lead/developer/tester.md`는 백업), herdr 패널 `tastile-developer`→`tastile-dev`, `tastile-tester`→`tastile-qa`, 볼트 노트 2개.
- 변경: `_herdr.sh` `agent_pane`에서 v3.0 이전 이름 별칭 삭제. `install.sh` 정리 문구를 "예전 에이전트·스킬"로.
- 다른 PC(회사 PC): 돌고 있는 `cycle.sh`가 없을 때 `git pull && bash install.sh`. 예전 이름 패널은 `herdr agent rename <패널> <라벨>-dev`(또는 `-qa`)로 바꾸거나 닫는다. 그대로 두면 `spawn.sh`가 새 패널을 하나 더 띄운다.
