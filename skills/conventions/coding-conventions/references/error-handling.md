> 참고 자료 (v1 스킬 `error-handling` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: 예외 처리, 에러 응답, 로깅, 재시도 로직을 설계하거나 리뷰할 때 사용. try-catch 작성, 커스텀 예외 클래스 설계, 글로벌 예외 핸들러 구현, 에러 로그 레벨 결정, 외부 API 호출 실패 처리, 트랜잭션 롤백 전략 등을 다룰 때 트리거. 백엔드 개발 시 에러 관련 결정이 필요한 모든 상황.

# Error Handling Principles

백엔드 개발 시 에러를 일관되고 안전하게 처리하기 위한 원칙.

## 1. 기본 원칙

### 에러는 숨기지 말고 드러내라
- 조용히 삼키는 catch 금지: `catch (Exception e) { }`
- 최소한 로깅은 반드시
- 복구 가능한지 판단 후 재시도/전파/변환 결정

### Fail Fast
- 잘못된 입력은 가능한 빨리 발견 (검증 레이어에서)
- 깊은 곳에서 터지면 디버깅 지옥
- 메서드 진입 시점에 precondition 검증

### 예외는 예외적 상황에만
- 정상 흐름 제어에 예외 쓰지 않기
- 예: "사용자 존재 여부 확인"은 예외가 아니라 `Optional` 또는 boolean

## 2. 예외 계층 설계

### 도메인별 예외 클래스
```java
// 최상위 비즈니스 예외
public abstract class BusinessException extends RuntimeException {
    private final String code;
    
    protected BusinessException(String code, String message) {
        super(message);
        this.code = code;
    }
}

// 도메인별 구체 예외
public class UserNotFoundException extends BusinessException {
    public UserNotFoundException(Long userId) {
        super("USER_NOT_FOUND", 
              "사용자를 찾을 수 없습니다: " + userId);
    }
}
```

### 예외 분류
- **Checked Exception**: 복구 가능, 호출자가 처리 강제 (Java 한정)
- **Unchecked/Runtime Exception**: 프로그래밍 오류 또는 복구 불가
- **비즈니스 예외**: 도메인 규칙 위반 (대부분 Unchecked)
- **시스템 예외**: 인프라 문제 (DB 연결 실패 등)

### 원칙
- 비즈니스 예외는 RuntimeException 상속 (Java)
- 일반 Exception 잡지 말고 구체 타입 지정
- 예외에 필요한 컨텍스트 담기 (ID, 상태 등)

## 3. 글로벌 예외 핸들러

### Spring Boot 예시
```java
@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(BusinessException.class)
    public ResponseEntity<ErrorResponse> handleBusiness(BusinessException e) {
        log.warn("Business error: {}", e.getMessage());
        return ResponseEntity
            .status(HttpStatus.BAD_REQUEST)
            .body(ErrorResponse.of(e.getCode(), e.getMessage()));
    }

    @ExceptionHandler(UserNotFoundException.class)
    public ResponseEntity<ErrorResponse> handleNotFound(UserNotFoundException e) {
        return ResponseEntity
            .status(HttpStatus.NOT_FOUND)
            .body(ErrorResponse.of(e.getCode(), e.getMessage()));
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<ErrorResponse> handleUnexpected(Exception e) {
        log.error("Unexpected error", e);
        return ResponseEntity
            .status(HttpStatus.INTERNAL_SERVER_ERROR)
            .body(ErrorResponse.of("INTERNAL_ERROR", "서버 오류가 발생했습니다"));
    }
}
```

### 원칙
- 컨트롤러에 try-catch 도배하지 말 것
- 예외 타입별로 HTTP 상태 코드 매핑
- 최상위 Exception 핸들러는 반드시 있어야 함 (누락 방지)
- 내부 에러 메시지를 클라이언트에 그대로 노출하지 말 것 (보안)

## 4. 에러 응답 형식

### 표준 형식
```json
{
  "error": {
    "code": "USER_NOT_FOUND",
    "message": "사용자를 찾을 수 없습니다",
    "timestamp": "2026-04-22T10:30:00Z",
    "path": "/api/v1/users/123",
    "details": [
      {
        "field": "userId",
        "issue": "존재하지 않는 ID"
      }
    ]
  }
}
```

### 원칙
- `code`는 불변 식별자 (클라이언트 분기 처리용)
- `message`는 사용자용 메시지 (i18n 가능)
- 스택 트레이스는 절대 응답에 포함하지 말 것
- 민감 정보(SQL, 내부 경로, 시스템 정보) 노출 금지

## 5. 로깅

### 로그 레벨 기준
| 레벨 | 언제 쓰나 | 예시 |
|------|-----------|------|
| ERROR | 복구 불가, 즉시 조치 필요 | DB 연결 실패, NullPointerException |
| WARN | 복구 가능하지만 주의 필요 | 재시도 후 성공, 비즈니스 규칙 위반 |
| INFO | 주요 이벤트 추적 | 요청 수신, 작업 완료 |
| DEBUG | 개발/디버깅용 | 변수 값, 조건 분기 |
| TRACE | 상세 흐름 추적 | 메서드 진입/종료 |

### 로깅 원칙
- **예외 객체 전체를 로그에 넘기기**: `log.error("failed", e)` (스택 트레이스 보존)
- **메시지에 e.getMessage() 넣지 말기**: 스택 트레이스 유실
- **민감 정보 로깅 금지**: 비밀번호, 토큰, 개인정보
- **구조화된 로깅**: key-value 형식으로 검색 가능하게
- **같은 에러 반복 로깅 주의**: 레이어마다 찍으면 노이즈

### 잘못된 예
```java
// 스택 트레이스 유실
log.error("failed: " + e.getMessage());

// 민감 정보 노출
log.info("user login: " + user.getPassword());

// 예외 삼킴
try {
    doSomething();
} catch (Exception e) {
    // 침묵
}
```

### 좋은 예
```java
try {
    doSomething();
} catch (ExternalApiException e) {
    log.error("External API call failed: userId={}, operation={}", 
              userId, operation, e);
    throw new BusinessException("EXTERNAL_API_ERROR", "외부 서비스 오류");
}
```

## 6. 외부 API 호출 실패

### 재시도 전략
- **지수 백오프**: 1초 → 2초 → 4초 → 8초
- **최대 재시도 횟수 제한**: 보통 3~5회
- **Jitter 추가**: 동시 재시도 방지
- **멱등성 보장된 요청만 재시도** (POST는 신중하게)

### Circuit Breaker
- 연속 실패 시 일정 시간 요청 차단
- 장애 서비스에 부하 집중 방지
- Resilience4j, Hystrix 등 활용

### 타임아웃
- Connect timeout + Read timeout 둘 다 설정
- 기본값 믿지 말 것 (무한 대기 위험)
- 타임아웃은 SLA에 맞춰 짧게

## 7. 트랜잭션과 예외

### 롤백 규칙
```java
@Transactional  // 기본: RuntimeException만 롤백
@Transactional(rollbackFor = Exception.class)  // 명시적
```

### 원칙
- Checked Exception은 기본 롤백 안 됨 (Spring)
- 비즈니스 예외는 반드시 RuntimeException 상속
- 트랜잭션 경계 명확히 (서비스 레이어)
- 트랜잭션 안에서 외부 API 호출 금지 (커넥션 점유)

## 8. 검증 (Validation)

### 계층별 검증
- **DTO 레이어**: 형식 검증 (`@Valid`, `@NotNull`, `@Email`)
- **서비스 레이어**: 비즈니스 규칙 검증
- **도메인 레이어**: 불변식 검증 (생성자, 메서드)

### 예시
```java
public class CreateUserRequest {
    @NotBlank
    @Email
    private String email;
    
    @NotBlank
    @Size(min = 8, max = 20)
    private String password;
}

// 서비스에서
public User createUser(CreateUserRequest request) {
    if (userRepository.existsByEmail(request.getEmail())) {
        throw new DuplicateEmailException(request.getEmail());
    }
    // ...
}
```

## 9. 공통 체크리스트

에러 처리 코드 작성/리뷰 시 확인:

- [ ] 빈 catch 블록 없는가?
- [ ] 예외가 적절히 전파되거나 변환되는가?
- [ ] 글로벌 예외 핸들러가 있는가?
- [ ] 최상위 Exception 핸들러가 있는가 (누락 방지)?
- [ ] 스택 트레이스가 응답에 노출되지 않는가?
- [ ] 민감 정보가 로그에 남지 않는가?
- [ ] 로그 레벨이 적절한가?
- [ ] 외부 API 호출에 타임아웃이 있는가?
- [ ] 재시도 로직이 멱등성을 고려하는가?
- [ ] 트랜잭션 롤백 규칙이 명확한가?

## 10. 안티패턴

### 피해야 할 것
- 빈 catch 블록 (침묵하는 에러)
- `catch (Exception e)` 로 모든 예외 잡기
- 예외를 흐름 제어에 사용
- 스택 트레이스 없이 메시지만 로깅
- 내부 구현 정보를 응답에 노출
- 컨트롤러마다 try-catch 반복
- 로그 레벨 구분 없이 모든 걸 ERROR로

## 예외 상황

일반 원칙으로 해결 안 되는 상황:
- **비동기 처리**: CompletableFuture 예외는 별도 체이닝 필요
- **배치 처리**: 일부 실패 시 전체 롤백 vs 개별 계속 진행 선택
- **이벤트 기반**: 실패 시 DLQ(Dead Letter Queue) 설계
- **분산 트랜잭션**: Saga 패턴, 보상 트랜잭션

이런 경우는 상황에 맞는 별도 패턴 적용.
