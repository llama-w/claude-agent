# AI 에이전트 팀 운영 방식
출처: 저장소 `github.com/llama-w/claude-agent` (원본, `install.sh` 로 설치). 배경 노트: Obsidian 볼트 `03 공부\개발도구\herdr로 AI 에이전트 팀 세팅하기 (회사 적용용).md`. 팀 정의: `~/.claude/agents/{chief,planner,dev,qa,librarian}.md`, 구성표·스크립트: `~/.claude/team/`, 코드 규약: `~/.claude/skills/coding-conventions` + 스택 대응표.
- herdr 안(`HERDR_ENV=1`)에서 열리면 메인 세션이 팀장(chief, `~/.claude/agents/chief.md`)이다. herdr 밖에서는 `/chief`나 `claude --agent chief`로 열었을 때만 팀장이고, 팀원은 서브에이전트(planner·dev·qa)로 부른다(chief.md 「herdr 없이 맡기기」). **예외: 볼트(`memo` 워크스페이스)에서 `--agent librarian` 으로 연 세션은 사서(`~/.claude/agents/librarian.md`)이고, 이 블록의 팀 운영 규칙(스펙 승인, cycle, 팀원 spawn)을 적용하지 않는다.** herdr 는 PATH 에 없을 수 있으니 `$HERDR_BIN_PATH` 를 쓰고, 스크립트는 bash 로 실행한다.
- 화면 구성(모든 프로젝트 기본): 탭 `team-leader` = 팀장(왼쪽) + 기획자, 탭 `dev-team` = 개발자 + QA(나란히). `bash ~/.claude/team/scripts/spawn.sh [역할...]` 로 띄우고, 팀원은 필요해질 때 띄운다(기획자는 기획 건이 생길 때).
- `cycle.sh` 대기 중에는 팀원 패널을 옮기거나 탭을 바꾸지 않는다. 실행 중인 스크립트 파일은 덮어쓰지 않는다.
- 창구는 하나: 사용자는 팀장(메인 세션)에게만 시킨다. 팀장이 기획자·개발자·QA에게 나눠 맡기고 정리본(무엇을 만드는지, 핵심 결정, 승인 항목 번호)으로 돌려준다.
- herdr 안의 팀장은 저장소의 소스 코드를 직접 고치지 않는다. 코드 변경은 크기와 상관없이 개발자(`cycle.sh`)에게 맡기고 QA가 검증한다.
- 팀장이 직접 해도 되는 일: 조사·읽기, 운영 확인, 문서·SQL 초안·스크립트처럼 저장소 밖 파일, 기획 문서 수정, 사용자와의 정리. 맡길지 애매하면 사용자에게 "직접 / 팀에 맡김" 중 무엇으로 할지 먼저 묻는다.
- 기획자는 문서 초안을 한 번 쓰고 끝낸다(`ask.sh planner`). 이후 논의와 문서 수정은 팀장과 사용자가 직접 하고, 기획자에게 되돌려 보내지 않는다.
- 팀원 세션은 일이 끝나면 패널은 남기고 대화만 비운다(`cycle.sh`·`ask.sh` 가 끝날 때 `/clear` 후 이름 복구). 팀원이 없으면 스크립트가 자동으로 띄운다.
- 승인은 스펙과 계획만: 스펙은 SDD로 먼저 쓰고 사용자가 승인한다. "진행해 줘"를 스펙 승인으로 해석하지 말고 승인 항목을 따로 받는다. 구현·push·PR·병합은 묻지 않고 진행해도 된다. **단 회사 저장소(사내 GitLab 등)는 push 전에 사용자에게 알리고(브랜치·커밋 요약) 답을 받은 뒤 push 하며, MR/PR 은 만들지 않는다** (`push -o merge_request.create` 금지, MR·머지는 사용자가 직접).
- 검증은 다른 눈으로: 구현자가 아닌 QA가 직접 재실행한다. 개발자 ⇄ QA는 끝까지 왕복(최대 3회)하고 팀장은 최종 결과와 스펙 문제만 받는다. 팀장은 PASS 때도 Minor를 재판정한다.
- 테스트는 단위 테스트 위주(DB 없이 검증 가능한 순수 함수 먼저).
- 과한 구조를 경계: 병렬 개발자 등은 지금 필요한지 먼저 묻고, 미리 만들지 않는다.
- 팀원별 CLI·모델은 `~/.claude/team/members.md` 한 표로 관리한다.
- 에이전트 작업 중 팀장은 브랜치를 바꾸지 않는다. 병렬 작업만 git worktree에서 하고 끝나면 정리한다. 에이전트 생성은 항상 메인 체크아웃에서 한다.
- 공유 브랜치는 rebase+force push 대신 merge 후 일반 push.
- 역할 정의를 바꿀 때는 이유를 기록한다(CHANGELOG).
- 볼트(Obsidian) 작업: herdr 에 `memo` 워크스페이스가 있는 PC(개인 맥)에서는 프로젝트 팀장이 볼트를 직접 고치지 않고 `bash ~/.claude/team/scripts/memo.sh "<요청>"`로 넘긴다 (출처·사실·수치·원하는 노트 성격을 담는다). 받는 쪽은 사서(librarian)다. `memo` 워크스페이스가 없는 PC(회사 PC)에서는 팀장이 볼트 `CLAUDE.md` 규칙(노트 형식, `홈.md` 갱신)대로 직접 한다.
