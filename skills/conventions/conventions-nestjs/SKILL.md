---
name: conventions-nestjs
description: TypeScript / NestJS (Fastify, TypeORM) 저장소에서 공통 설계 원칙(coding-conventions)을 어떻게 쓰는지 보여 주는 대응표. DIDIM(lx-daejeon-auth/bdp/juso)의 실제 코드에서 뽑았다. NestJS 백엔드 코드를 쓰거나 고치거나 검증할 때 coding-conventions 다음에 읽는다.
---

# NestJS 대응표 (DIDIM 기준)

먼저 `coding-conventions`를 읽는다. 이 표는 **DIDIM의 기존 코드**에서 뽑았다. 공통 원칙과 다른 곳은 기존 코드가 이긴다 (아래 "공통 원칙과 다른 점").

## 원칙 → NestJS 모양

| 원칙 | NestJS에서 (DIDIM 예) |
|---|---|
| 계층 | `{domain}.controller.ts` → `{domain}.service.ts` → TypeORM 엔티티/`DataSource` |
| 모듈 | 도메인 폴더마다 `{domain}.module.ts` (Spring 패키지 + `@Configuration`에 해당) |
| 규칙 함수 | `{domain}.rules.ts` 순수 함수 + `{domain}.rules.spec.ts` (예 `attachment.rules.ts`, `contractor-applicant.rules.ts`). 상태 계산은 `plan-main-status.ts`처럼 별도 파일 |
| 요청 DTO | `dto/{domain}.dto.ts`의 class. `class-validator`(`@IsString`, `@MaxLength`, `@IsOptional`) + `@ApiProperty`/`@ApiPropertyOptional({ example, description })` |
| 부분 수정 | Update DTO는 모든 필드 `?` + `@IsOptional()`. "보내지 않은 항목은 그대로 둔다"를 클래스 주석에 쓴다 |
| 응답 | 래핑하지 않는다. Service가 돌려준 객체를 그대로 반환한다 (Spring의 `ResponseDto`에 해당하는 것 없음) |
| 예외 | `throw new BizException(상태코드, "CODE", "메시지")` → 응답 `{ statusCode, message, code }`. 전역 필터 `common/logging/all-exceptions.filter.ts` |
| 인증·권한 | `@UseGuards(JwtAuthGuard)` + `@Roles("PLANNER")` + `@CurrentUser() user: AuthUser`. 내부 API는 `InternalKeyGuard` |
| API 문서 | 컨트롤러 메서드에 `@ApiOperation({ summary, description })`. description에 응답 모양과 에러 코드(`409 PLAN_ALREADY_SUBMITTED`)를 쓴다. 태그는 `common/swagger/tags.ts`의 `SWAGGER_TAGS` |
| 경로 파라미터 | `@Param("siteId", ParseIntPipe) siteId: number` |
| DB | 단순 CRUD는 TypeORM 엔티티(`{name}.entity.ts`), 목록·집계는 `this.ds.query(sql, params)`로 파라미터 바인딩(`$1`). `synchronize=false`, 스키마 변경은 DDL 파일 |
| 트랜잭션 | `this.ds.transaction(async (m) => { ... })` |
| 테스트 | Jest, `*.spec.ts`를 소스 옆에 둔다. rules·순수 함수 우선. 인증이 필요한 테스트는 `common/auth/testing`의 테스트 토큰 |
| 린트 | `npm run lint`(eslint), `npm run format`(prettier), `npm run build`(타입체크) |

## 공통 원칙과 다른 점 (기존 코드 우선)
1. 응답 래핑 없음 → 새 엔드포인트도 래핑하지 않는다.
2. API 문서를 docs 파일로 분리하지 않음 → 컨트롤러에 둔다.
3. 응답 변환 `from()` 정적 팩토리가 일반적이지 않음 → Service가 응답 객체를 만든다. 응답 모양이 복잡하면 Service 안의 private 함수(예 `toMeta`)로 뺀다. 새 파일 종류(`*.mapper.ts` 등)를 만들지 않는다.
4. 요청 DTO → 엔티티 변환 `toEntity()`도 일반적이지 않음 → Service에서 매핑한다.

## 이름
- 파일: kebab-case + 역할 접미사 (`site-access.service.ts`, `supervisor-registry.module.ts`).
- 클래스: PascalCase + 역할 (`SiteService`, `CreateSiteDto`, `ListSitesQueryDto`).
- DB 컬럼은 대문자 약어(예 `PROG_STEP_CD`, `STAE`). 새 컬럼은 DB 정의서(`db-physical.dbml`)의 약어를 따른다.
- 에러 코드: 대문자 스네이크 (`INVALID_PNU`, `PNU_LOCKED`).

## 하지 말 것
- 컨트롤러에 비즈니스 로직.
- 문자열 결합으로 SQL 만들기 (`${}` 템플릿에 사용자 입력 넣기 금지, 파라미터 바인딩).
- `HttpException`을 직접 만들어 에러 모양을 바꾸기 (`BizException` 사용).
- 엔티티에 `synchronize`로 스키마 바꾸기.
- gRPC 관련 코드 추가 (제거 대상).

## 참고 자료
- 공통: `../coding-conventions/references/` (api-design, db-design, error-handling, layered-architecture). Spring 예시는 원칙만 가져간다.
