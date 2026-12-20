---
name: conventions-spring
description: Java / Spring Boot (MyBatis 중심, 일부 JPA) 저장소에서 공통 설계 원칙(coding-conventions)을 어떻게 쓰는지 보여 주는 대응표. Spring 백엔드 코드를 쓰거나 고치거나 검증할 때 coding-conventions 다음에 읽는다. 세부 예시는 이 스킬의 references/ 에 있다.
---

# Spring Boot 대응표

먼저 `coding-conventions`를 읽는다. 기존 코드가 이 표와 다르면 기존 코드를 따른다.

## 원칙 → Spring 모양

| 원칙 | Spring에서 |
|---|---|
| 계층 | `controller` → `service` → `mapper`(MyBatis) 또는 `repository`(JPA) |
| 규칙 함수 | `service` 안의 정적 메서드 대신 도메인 패키지의 `{Domain}Rules`(final 클래스, static 메서드, Spring 의존 없음) |
| 요청 변환 | Request DTO 인스턴스 메서드 `toVo()` |
| 응답 변환 | Response DTO `public static {Domain}Response from({Domain}Vo vo)` |
| 객체 생성 | Lombok `@Builder`. Request DTO는 `@Getter @NoArgsConstructor`, Response DTO는 `@Getter @Builder` |
| 입력 검증 | Request DTO의 `@NotBlank`, `@Size` 등 + Controller의 `@Valid` |
| 응답 모양 | 모든 응답을 `ResponseDto<T>`로 감싼다. 목록은 `PageResponseDto<T>` |
| 예외 | 도메인 예외(`BusinessException` + `ErrorCode` enum) → `@RestControllerAdvice` 전역 핸들러 |
| API 문서 | `{Domain}Docs` 인터페이스에 `@Tag`, `@Operation`, `@ApiResponse`. Controller는 `implements {Domain}Docs` + `@Override`만 |
| 필드 문서 | DTO 필드마다 `@Schema(description, example)`, 코드값은 `allowableValues` |
| 트랜잭션 | Service 메서드에 `@Transactional`. 조회는 `readOnly = true` |
| SQL | MyBatis XML, 값에는 `#{}`만 쓴다. `${}`는 스키마·테이블·컬럼 같은 식별자에만, 코드의 허용 목록으로 검증한 값일 때만 쓴다. 동적 조건은 `<where>`, `<set>`, `<if>` |
| 페이징 | `COUNT` 쿼리와 `SELECT` 쿼리의 조건을 같게 둔다 |
| 테스트 | JUnit 5 + Mockito(BDDMockito `given`/`then`) + AssertJ. Rules·Service 단위 테스트 우선, Mapper는 필요할 때 `@MybatisTest` |

## 패키지 (기본)
```
{pkg}/
├── global/  dto/(ResponseDto, PageResponseDto)  exception/  config/
└── api/{domain}/
    ├── docs/{Domain}Docs
    ├── controller/{Domain}Controller,  controller/dto/request|response/
    ├── service/{Domain}Service,  {Domain}Rules   (아래 「이름」의 Service 규칙)
    ├── mapper/{Domain}Mapper (+ resources/mapper/{domain}/{Domain}Mapper.xml)
    └── exception/
```

## 이름
- Service: 인터페이스 + `impl/{Domain}ServiceImpl` 구조를 쓰는 모듈에서는 그 구조를 따른다. 새 모듈은 구현체가 하나면 `{Domain}Service` 클래스 하나로 둔다.
- DTO·VO 이름(`ReqDto`/`RequestDto`, `Vo`/`VO`)은 그 모듈의 기존 이름을 따른다.
- 필드는 camelCase. DB 컬럼 `lyr_nm` → `lyrNm` (행안부 표준 약어).
- 감사 필드(기존에 없을 때 기본값): `rgtrId`, `regDt`, `mdfrId`, `mdfcnDt`, `delYn('Y'/'N')`.
- Mapper 메서드: `select{Domain}List`, `select{Domain}`, `insert{Domain}`, `update{Domain}`, `delete{Domain}`(소프트 삭제).

## 하지 말 것
- Controller에 비즈니스 로직, Controller에 Swagger 어노테이션 중복.
- VO·Entity를 응답으로 그대로 반환.
- 문자열 결합으로 SQL 만들기. 값에 `${}` 쓰기 (식별자는 허용 목록으로 검증했을 때만 가능).
- Controller에서 try-catch로 에러 응답 만들기.

## 참고 자료 (필요할 때만 읽는다)
- `references/controller-pattern.md`: docs 인터페이스 분리, ResponseDto 래핑, URL 네이밍
- `references/dto-conversion.md`: `toVo()` / `from()`, Lombok 조합, 검증, `@Schema`
- `references/repository-pattern.md`: MyBatis Mapper·XML, 동적 쿼리, 페이징
- 공통: `../coding-conventions/references/` (api-design, db-design, error-handling, layered-architecture)
