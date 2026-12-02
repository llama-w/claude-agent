> 참고 자료 (v1 스킬 `layered-architecture` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: 백엔드 애플리케이션을 레이어로 구조화할 때 사용. Controller/Service/Repository 분리, 도메인 모델 vs DTO, 의존성 방향, 트랜잭션 경계, 레이어 간 데이터 변환, 비즈니스 로직 위치 결정 등을 다룰 때 트리거. 새 기능 구현, 기존 코드 리팩토링, 아키텍처 리뷰 상황 모두 포함.

# Layered Architecture Principles

백엔드 애플리케이션의 관심사를 레이어로 분리하여 유지보수성을 확보하기 위한 원칙.

## 1. 기본 레이어 구조

```
┌─────────────────────────────────────────┐
│  Presentation Layer (Controller)        │  ← 외부 요청 처리
├─────────────────────────────────────────┤
│  Application Layer (Service/UseCase)    │  ← 비즈니스 로직 오케스트레이션
├─────────────────────────────────────────┤
│  Domain Layer (Entity/Domain Service)   │  ← 핵심 비즈니스 규칙
├─────────────────────────────────────────┤
│  Infrastructure Layer (Repository/외부) │  ← DB, 외부 API
└─────────────────────────────────────────┘
```

### 의존성 방향
**상위 → 하위만 허용.** 하위가 상위를 알면 안 됨.
- Controller → Service → Repository (OK)
- Repository → Service (NO)

## 2. 각 레이어 책임

### Presentation Layer (Controller)
**역할**: HTTP 요청/응답 처리, 입력 검증, 응답 변환

**해야 할 것**:
- 요청 파라미터 받기
- DTO로 검증 (`@Valid`)
- Service 호출
- 응답 DTO 반환
- HTTP 상태 코드 결정

**하지 말 것**:
- 비즈니스 로직
- DB 직접 접근
- 여러 서비스 조합 (얇게 유지)
- 도메인 엔티티 직접 반환

```java
@RestController
@RequestMapping("/api/v1/users")
public class UserController {
    private final UserService userService;
    
    @PostMapping
    public ResponseEntity<UserResponse> create(
        @Valid @RequestBody CreateUserRequest request
    ) {
        User user = userService.create(request.toCommand());
        return ResponseEntity
            .status(HttpStatus.CREATED)
            .body(UserResponse.from(user));
    }
}
```

### Application Layer (Service)
**역할**: 유스케이스 실행, 트랜잭션 경계, 도메인 조합

**해야 할 것**:
- 트랜잭션 관리 (`@Transactional`)
- 여러 도메인 객체/서비스 조합
- 권한 체크
- 외부 시스템 연동 조율
- 이벤트 발행

**하지 말 것**:
- HTTP 관련 코드 (request, response 몰라야)
- SQL 직접 작성 (Repository에 위임)
- 도메인의 핵심 비즈니스 규칙 (Domain Layer에 위임)

```java
@Service
@RequiredArgsConstructor
public class UserService {
    private final UserRepository userRepository;
    private final EmailService emailService;
    
    @Transactional
    public User create(CreateUserCommand command) {
        if (userRepository.existsByEmail(command.email())) {
            throw new DuplicateEmailException(command.email());
        }
        
        User user = User.create(command);  // 도메인 로직은 Entity에
        User saved = userRepository.save(user);
        
        emailService.sendWelcome(saved);
        return saved;
    }
}
```

### Domain Layer (Entity/Value Object)
**역할**: 핵심 비즈니스 규칙, 불변식(invariant) 보장

**해야 할 것**:
- 엔티티의 상태 변경 규칙
- 검증 로직
- 도메인 이벤트
- 값 객체(VO)

**하지 말 것**:
- 인프라 의존 (DB, HTTP, 파일 시스템)
- 프레임워크 종속 (최소화)
- 다른 엔티티 직접 변경 (ID만 참조)

```java
@Entity
public class User {
    @Id @GeneratedValue
    private Long id;
    private String email;
    private String passwordHash;
    private UserStatus status;
    
    // 정적 팩토리 메서드로 생성 규칙 강제
    public static User create(CreateUserCommand command) {
        validateEmail(command.email());
        return new User(
            command.email(),
            PasswordHasher.hash(command.password()),
            UserStatus.ACTIVE
        );
    }
    
    // 상태 변경은 메서드로 (setter 금지)
    public void deactivate() {
        if (this.status == UserStatus.DELETED) {
            throw new IllegalStateException("이미 삭제된 사용자");
        }
        this.status = UserStatus.INACTIVE;
    }
}
```

### Infrastructure Layer (Repository)
**역할**: 외부 시스템 연동 (DB, API, 메시지 큐 등)

**해야 할 것**:
- DB CRUD
- 외부 API 호출
- 파일 I/O
- 캐싱

**하지 말 것**:
- 비즈니스 로직
- 상위 레이어 의존

```java
public interface UserRepository {
    Optional<User> findById(Long id);
    boolean existsByEmail(String email);
    User save(User user);
}

@Repository
public class UserRepositoryImpl implements UserRepository {
    // JPA/JDBC 구현
}
```

## 3. 데이터 변환

### 레이어별 객체
| 레이어 | 객체 | 용도 |
|--------|------|------|
| Presentation | Request / Response DTO | HTTP 직렬화 |
| Application | Command / Query | 유스케이스 입력 |
| Domain | Entity / VO | 비즈니스 상태 |
| Infrastructure | Entity (JPA) / Record | 영속성 |

### 변환 책임
- **DTO → Command**: Controller (또는 DTO 자체 메서드)
- **Command → Entity**: Service 또는 Entity 팩토리
- **Entity → Response DTO**: Controller (또는 Mapper)

### MapStruct 등 자동 매핑
- 보일러플레이트 줄임
- 단, 복잡한 변환은 수동 작성이 명확

## 4. 레이어 간 결합도 낮추기

### 인터페이스 활용 (DIP)
상위 레이어가 하위 구현이 아닌 추상화에 의존.

```java
// Service는 Repository 인터페이스에만 의존
public class UserService {
    private final UserRepository userRepository;  // 인터페이스
    // UserRepositoryImpl (JPA) 몰라도 됨
}
```

### 포트-어댑터 패턴 (Hexagonal)
- Port: 애플리케이션이 외부에 요구하는 인터페이스
- Adapter: 실제 구현 (JPA, REST client, Kafka 등)

### 패키지 구조 예시
```
com.company.user
├── controller/      # Presentation
│   ├── UserController.java
│   └── dto/
├── service/         # Application
│   ├── UserService.java
│   └── command/
├── domain/          # Domain
│   ├── User.java
│   └── UserRepository.java     (인터페이스)
└── infrastructure/  # Infrastructure
    └── UserRepositoryImpl.java
```

## 5. 트랜잭션 경계

### 원칙
- **트랜잭션은 Service 레이어에서 시작**
- Controller는 트랜잭션 몰라도 됨
- Repository는 이미 있는 트랜잭션에 참여

### @Transactional 위치
```java
@Service
public class OrderService {
    
    @Transactional  // 쓰기 트랜잭션
    public Order create(CreateOrderCommand cmd) {
        // 여러 Repository 호출이 하나의 트랜잭션으로
    }
    
    @Transactional(readOnly = true)  // 읽기 전용
    public Order findById(Long id) {
        return orderRepository.findById(id);
    }
}
```

### 트랜잭션 안에서 하지 말 것
- 외부 API 호출 (네트워크 타임아웃 = DB 커넥션 점유)
- 긴 배치 작업
- 대용량 파일 처리

→ 필요하면 이벤트 발행으로 분리

## 6. 비즈니스 로직은 어디에?

### 판단 기준

**Entity에 둘 것**:
- 단일 엔티티의 상태 변경 규칙
- 불변식 검증
- 자기 필드만으로 계산 가능한 로직

**Domain Service에 둘 것**:
- 여러 엔티티에 걸친 비즈니스 규칙
- 외부 정책에 의존하지만 인프라는 아닌 로직

**Application Service에 둘 것**:
- 유스케이스 흐름 (조회 → 검증 → 실행 → 저장)
- 트랜잭션 경계
- 외부 시스템 호출 조율

### 안티패턴: Anemic Domain Model
모든 로직이 Service에 있고 Entity는 getter/setter만 있는 구조.
→ Entity에 행위 넣기.

```java
// 안 좋음
orderService.cancelOrder(order);  // 서비스가 order의 상태 변경

// 좋음
order.cancel();  // order가 자기 상태 변경
orderRepository.save(order);
```

## 7. 공통 체크리스트

레이어드 아키텍처 리뷰 시 확인:

- [ ] Controller가 얇은가 (비즈니스 로직 없는가)?
- [ ] Service에서 HTTP 객체(Request/Response) 쓰지 않는가?
- [ ] Repository가 비즈니스 로직 포함하지 않는가?
- [ ] 도메인 Entity가 setter 남발하지 않는가?
- [ ] 트랜잭션 경계가 Service 레이어에 있는가?
- [ ] 트랜잭션 안에서 외부 API 호출하지 않는가?
- [ ] 레이어 간 의존성 방향이 일관되는가?
- [ ] DTO와 Entity가 명확히 분리되는가?
- [ ] 순환 의존 없는가?

## 8. 안티패턴

### 피해야 할 것

**1. God Service**
- 한 Service가 모든 도메인 다룸
- → 도메인별로 분리

**2. Leaky Abstraction**
- Service가 HttpServletRequest 받음
- → DTO/Command로 변환 후 전달

**3. Entity 직접 노출**
- Controller가 JPA Entity를 그대로 응답
- → Response DTO로 변환

**4. Repository에 비즈니스 로직**
- `userRepository.findActiveUsersAndSendEmail()`
- → Service가 조회 + 비즈니스 처리

**5. 순환 의존**
- ServiceA가 ServiceB를, ServiceB가 ServiceA를 호출
- → 이벤트 또는 상위 오케스트레이션으로 분리

**6. Service → Controller 호출**
- 완전한 방향 위반
- → 공통 로직이면 Service끼리 or 유틸리티로

## 9. 언제 레이어드가 안 맞는가

### 대안 고려
- **매우 간단한 CRUD**: 레이어드가 과함 → 단순 구조
- **복잡한 도메인**: DDD 전술 패턴 추가
- **읽기/쓰기 분리 필요**: CQRS
- **이벤트 중심**: Event-Driven Architecture
- **마이크로서비스**: 서비스 단위로 각자 레이어드

### 원칙
레이어드는 **기본값**. 프로젝트 성격에 맞게 변형.

## 10. 실전 팁

### Service 크기 관리
- Service 클래스가 너무 커지면 유스케이스별 분리
- `UserService` → `UserRegistrationService`, `UserProfileService`

### Facade 패턴
여러 Service 조합이 필요한 복잡한 유스케이스:
```java
@Service
public class OrderCheckoutFacade {
    private final OrderService orderService;
    private final PaymentService paymentService;
    private final InventoryService inventoryService;
    
    @Transactional
    public CheckoutResult checkout(CheckoutCommand cmd) {
        // 여러 서비스 조합
    }
}
```

### 테스트 전략
| 레이어 | 테스트 방식 |
|--------|-------------|
| Controller | MockMvc, WebTestClient |
| Service | Mockito로 Repository 모킹 |
| Domain | 순수 단위 테스트 (의존성 없음) |
| Repository | @DataJpaTest, Testcontainers |

### 모듈 분리
큰 프로젝트는 레이어를 모듈(Gradle/Maven)로:
```
:domain       (의존성 없음)
:application  (:domain 의존)
:presentation (:application 의존)
:infrastructure (:domain 의존)
```

→ 컴파일 레벨에서 의존 방향 강제
