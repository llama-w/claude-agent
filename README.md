# claude-agent v2

Claude Code 에이전트 팀(팀장·기획자·개발자·테스터)과 코드 규약 스킬을 담은 저장소다. herdr 패널 위에서 돈다.

- v1(태그 `v1`): llama-ja/py 에이전트 8개 + 스킬 11개. 단독 호출형.
- v2: 팀 4역할 + 순환 스크립트 + 언어 무관 규약 1장과 스택별 대응표.

## 구조

```
agents/                 팀 역할 정의 → ~/.claude/agents/
  lead.md               팀장 (메인 세션). 계획, 스펙, 분배, 판정, push
  planner.md            기획자. 스펙 초안을 한 번 쓰고 끝낸다
  developer.md          개발자. 브리프 하나를 TDD로 구현하고 커밋한다
  tester.md             테스터. 인수 조건으로 검증만 한다 (코드 수정 금지)
team/                   → ~/.claude/team/
  members.md            역할별 CLI·모델·탭 표
  CHANGELOG.md          역할·스크립트 변경 이유
  scripts/              spawn, cycle, ask, dispatch, relayout, memo, _herdr
skills/                 → ~/.claude/skills/<이름>/ (분류 폴더는 펼쳐서 설치)
  conventions/          coding-conventions(공통) + spring / fastapi / nestjs 대응표
  web/ coding-style/ persistence/ design/ architecture/   세부 예시 (v1 스킬)
claude-md-team-block.md ~/.claude/CLAUDE.md 에 넣는 팀 운영 규칙
install.sh / export.sh  설치 / 이 PC 설정을 저장소로 되담기
```

## 설치

1. herdr와 Claude Code를 설치하고 로그인한다.
2. 미리보기를 실행한다: `DRY_RUN=1 bash install.sh`
3. 설치한다: `bash install.sh`
   - 기존 파일은 `~/.claude/backup-team-<시각>/`에 백업된다.
   - `~/.claude/CLAUDE.md`의 `<!-- agent-team:start/end -->` 사이만 바뀐다.
4. 저장소 폴더에서 `herdr`를 띄우고 첫 패널에서 `claude --agent lead`를 실행한다.
5. 팀원은 미리 띄우지 않는다. 스크립트가 필요할 때 띄운다.

## 일하는 흐름

1. 사용자는 팀장에게만 요청한다.
2. 팀장이 기획자에게 스펙 초안을 맡긴다. `ask.sh planner <스펙> STATUS "<과제>"`
3. 팀장과 사용자가 스펙을 고치고 승인한다 (승인 항목 번호).
4. 팀장이 브리프를 쓰고 순환을 돌린다. `cycle.sh <스펙> <브리프> <작업폴더>`
5. 개발자 ⇄ 테스터가 최대 3회 왕복한다. 같은 태스크에서 2회 실패하면 개발자를 opus로 올린다.
6. 팀장은 최종 결과만 받는다: `0 PASS` / `2 MAX_ROUNDS` / `3 SPEC_ISSUE` / `4 DEV_ESCALATION`
7. 끝나면 팀원 대화를 비운다 (패널은 남김).

## 코드 규약

1. 개발자와 테스터는 `coding-conventions`를 먼저 읽는다.
2. 이어서 저장소 스택의 대응표(`conventions-spring` / `conventions-fastapi` / `conventions-nestjs`)를 읽는다.
3. 우선순위: 브리프·스펙 > 저장소 `CLAUDE.md` > 기존 코드 > 규약.
4. 포매팅은 문서가 아니라 저장소의 lint·format 도구가 정한다.
5. 저장소 `CLAUDE.md`에 쓸 스킬을 적어 두면 개발자가 고르지 않아도 된다. 예:
   ```
   ## 코드 규약
   - 스킬: coding-conventions, conventions-nestjs
   - 커밋 전 통과: npm run lint, npm run build, npm test
   ```

## 설정을 고친 뒤

1. `~/.claude`에서 역할·스크립트·스킬을 고친다.
2. `bash export.sh`로 저장소에 되담는다. 줄바꿈은 LF로 바뀐다.
3. 새 스킬은 분류 폴더를 정해 `skills/<분류>/<이름>/`에 한 번 손으로 넣는다.
4. 주의: export는 저장소를 이 PC 설정으로 덮는다. 다른 PC에서 고친 것이 있으면 먼저 `install.sh`로 맞춘다.
5. 주의: export는 이 PC의 팀 블록을 그대로 가져온다. 사내 주소 같은 값이 들어가지 않았는지 커밋 전에 확인한다.
