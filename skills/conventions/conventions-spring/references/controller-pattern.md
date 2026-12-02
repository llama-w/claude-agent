> 참고 자료 (v1 스킬 `controller-pattern` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: Spring Boot REST Controller를 docs 인터페이스와 구현체로 분리하는 패턴. Swagger 문서화(@Tag, @Operation, @ApiResponse 등)는 docs 인터페이스에만 두고 구현체는 로직만 깨끗하게 유지. 새 Controller 작성, 기존 Controller 리팩토링, API 문서화 작업 시 사용.

# Controller Pattern: Docs Interface + Implementation

LLAMA의 Spring Boot Controller 작성 패턴. Swagger 문서와 구현 로직을 분리하여 가독성과 유지보수성을 확보.

## 1. 기본 구조

```
api/{domain}/
├── docs/
│   └── {Domain}Docs.java          # Swagger 인터페이스
├── controller/
│   ├── {Domain}Controller.java    # 구현체
│   └── dto/
│       ├── request/
│       └── response/
└── service/
    └── {Domain}Service.java
```

## 2. Docs 인터페이스 작성 원칙

### 역할
- **Swagger 문서화 전담**
- 엔드포인트 경로 정의 (`@RequestMapping`)
- 메서드 시그니처 정의 (파라미터, 반환 타입)

### 반드시 인터페이스에 두는 것
- `@Tag` (클래스 레벨)
- `@RequestMapping` (클래스 레벨)
- `@Operation`, `@ApiResponse` (메서드 레벨)
- `@GetMapping`, `@PostMapping`, `@PatchMapping`, `@DeleteMapping`
- `@PathVariable`, `@RequestBody`, `@RequestParam`
- `@Valid`, `@ParameterObject`

### 예시

```java
package {pkg}.api.lyr.docs;

@Tag(name = "레이어 서비스 관리", description = "레이어 등록, 수정, 삭제, 상세 조회, 목록조회 기능")
@RequestMapping("/lyr")
public interface LyrDocs {

    @Operation(
            summary = "레이어 등록 API",
            description = """
                    레이어를 등록합니다.
                    
                    [필수 입력값]
                    - lyrNm: 레이어명
                    - lyrDataTyCd: 레이어데이터코드
                        - 01: 레이어그룹
                        - 02: 벡터
                    
                    [자동 생성값]
                    - lyrId: 레이어 ID (자동생성)
                    - regDt: 등록일시
                    """
    )
    @ApiResponse(responseCode = "201", description = "등록 성공")
    @PostMapping
    ResponseEntity<ResponseDto<LyrCreateResponseDto>> createLyr(
            @RequestBody @Valid LyrCreateRequestDto request
    ) throws Exception;
}
```

### @Operation description 작성 가이드

**Text block (`"""`) 활용**해서 구조화:

```
[필수 입력값]
- 필드명: 설명
    - 코드1: 의미
    - 코드2: 의미

[선택 입력값]
- 필드명: 설명

[자동 생성값]
- 필드명: 설명

[오류 케이스]
- HTTP 코드: 조건

[사용 예시]
METHOD /path
```

## 3. Controller 구현체 작성 원칙

### 역할
- docs 인터페이스 `implements`
- 실제 비즈니스 호출 로직만

### 작성 원칙
- `@RestController` 만 붙임 (`@RequestMapping`은 이미 인터페이스에)
- Swagger 어노테이션 절대 **중복 작성 금지** (인터페이스 것 상속)
- 메서드 구현은 최대한 얇게 (Service 호출 → 응답 래핑)

### 예시

```java
package {pkg}.api.lyr.controller;

@RestController
@RequiredArgsConstructor
public class LyrController implements LyrDocs {

    private final LyrService lyrService;

    @Override
    public ResponseEntity<ResponseDto<LyrCreateResponseDto>> createLyr(
            LyrCreateRequestDto request
    ) throws Exception {
        String rgtrId = SecurityUtil.getCurrentUserId();
        LyrInfoVo vo = lyrService.create(request.toVo(rgtrId));
        
        return ResponseEntity
                .status(HttpStatus.CREATED)
                .body(ResponseDto.success(LyrCreateResponseDto.from(vo)));
    }

    @Override
    public ResponseEntity<ResponseDto<LyrGetResponseDto>> getLyr(
            String lyrId
    ) throws Exception {
        LyrInfoVo vo = lyrService.findById(lyrId);
        return ResponseEntity.ok(
                ResponseDto.success(LyrGetResponseDto.from(vo))
        );
    }
}
```

## 4. 응답 래핑

### ResponseDto 사용 원칙
모든 응답은 `ResponseDto<T>` 로 래핑:

```java
// 단일 데이터
return ResponseEntity.ok(ResponseDto.success(data));

// 페이징 데이터 (이중 래핑)
return ResponseEntity.ok(
    ResponseDto.success(PageResponseDto.of(totalCount, pageSize, items))
);

// 성공 메시지만
return ResponseEntity.ok(ResponseDto.success());

// 에러 (보통 GlobalExceptionHandler에서 처리)
return ResponseEntity.status(HttpStatus.BAD_REQUEST)
    .body(ResponseDto.error("CODE", "메시지"));
```

### HTTP 상태 코드 매칭
| 동작 | 상태 코드 | 예시 |
|------|-----------|------|
| 조회 성공 | 200 OK | `ResponseEntity.ok(...)` |
| 생성 성공 | 201 Created | `ResponseEntity.status(CREATED)...` |
| 삭제 성공 | 204 No Content | `ResponseEntity.noContent().build()` or `ResponseDto<Void>` |
| 수정 성공 | 200 OK | `ResponseEntity.ok(...)` |

## 5. Endpoint 네이밍

### URL 패턴
- 기본 CRUD: 리소스 중심
  - `POST /lyr` : 생성
  - `GET /lyr` : 목록
  - `GET /lyr/{lyrId}` : 상세
  - `PATCH /lyr/update/{lyrId}` : 수정
  - `DELETE /lyr/delete/{lyrId}` : 삭제

**주의**: 팀 컨벤션이 `/update/{id}`, `/delete/{id}` 같은 동사 포함 패턴이라면 일관성 유지.
순수 REST는 `PATCH /lyr/{id}`, `DELETE /lyr/{id}` 지만 팀 스타일 우선.

### 도메인 접두어
- 행안부 약어 기반 네이밍
- 소문자 + 단수형 가능 (`/lyr`, `/usr`)

## 6. 체크리스트

Controller 작성/리뷰 시 확인:

- [ ] docs 인터페이스와 구현체 분리됐는가?
- [ ] Swagger 어노테이션이 docs에만 있는가 (중복 없는가)?
- [ ] `@RequestMapping`이 인터페이스에 있는가?
- [ ] 구현체가 `implements {Domain}Docs` 하는가?
- [ ] `@Override` 붙었는가?
- [ ] 모든 응답이 `ResponseDto<T>` 로 래핑됐는가?
- [ ] HTTP 상태 코드가 동작과 일치하는가?
- [ ] `@Operation` description이 구조화됐는가 ([필수], [선택], [자동], [오류])?
- [ ] 각 필드에 `@Schema` 설명 있는가?
- [ ] `@Valid` 로 Request DTO 검증하는가?

## 7. 안티패턴

### 피해야 할 것

**1. Swagger 어노테이션 양쪽에 중복**
```java
// 안 좋음
@Tag(name = "...")  // 인터페이스에 이미 있음
@RequestMapping("/lyr")
public class LyrController implements LyrDocs { ... }
```

**2. 구현체에만 Swagger 어노테이션**
```java
// 안 좋음: docs 패턴 의미 없음
public class LyrController {
    @Operation(...)
    @PostMapping
    public ... createLyr() { ... }
}
```

**3. Controller에 비즈니스 로직**
```java
// 안 좋음: Service 책임
public ResponseEntity<...> createLyr(...) {
    if (repository.existsByName(...)) { ... }  // 비즈니스 로직
    // ...
}
```

**4. 응답 래핑 누락**
```java
// 안 좋음: ResponseDto 없이 직접 반환
return ResponseEntity.ok(lyrService.create(...));
```

**5. Exception 직접 catch**
```java
// 안 좋음: GlobalExceptionHandler가 처리해야 함
try {
    lyrService.create(...);
} catch (Exception e) {
    return ResponseEntity.status(500).body(...);
}
```

## 8. 전역 처리와의 연계

Controller에서는 신경 안 써도 되는 것 (`global/` 패키지에서 처리):

- **예외 처리**: `@RestControllerAdvice` 클래스가 처리
- **검증 실패**: `@Valid` 실패 시 자동으로 400 응답
- **공통 응답 형식**: `ResponseDto` 로 통일

즉 Controller는 **정상 경로(happy path)만** 작성하면 됨. 예외는 던지기만.

## 9. 적용 범위

이 패턴은 다음 상황에 적용:
- REST API Controller
- Swagger 문서화가 필요한 경우
- 팀 전체가 일관된 컨트롤러 구조 유지 필요

다음 상황은 예외:
- 내부 Admin 전용 (Swagger 불필요)
- WebSocket, SSE (@Controller 용도 다름)
- GraphQL (Resolver 패턴 별도)
