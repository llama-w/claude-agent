> 참고 자료 (v1 스킬 `db-design` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: 데이터베이스 스키마를 설계하거나 리뷰할 때 사용. 테이블/컬럼 네이밍, 데이터 타입 선택, 기본키/외래키 설계, 인덱스 전략, 정규화/비정규화 판단, 소프트 삭제, 감사(audit) 컬럼, 마이그레이션 등을 다룰 때 트리거. 새 테이블 추가, 기존 스키마 변경, ERD 리뷰, 성능 최적화 상황 모두 포함.

# Database Schema Design Principles

백엔드 개발 시 관계형 DB 스키마를 설계하고 리뷰하기 위한 원칙.

## 1. 네이밍 컨벤션

### 테이블
- **복수형 또는 단수형 팀 합의 후 일관성 유지** (혼용 금지)
- **snake_case**: `user_profile` (not `UserProfile`, `userProfile`)
- **도메인 접두어 선택적**: `order_items` vs `ord_itm` (조직 규칙 따라)
- **예약어 피하기**: `user` → `users`, `order` → `orders`

### 컬럼
- **snake_case**: `created_at`, `user_id`
- **의미 명확**: `type` 대신 `user_type`, `payment_type`
- **bool 컬럼은 `is_`, `has_` 접두어**: `is_active`, `has_verified`
- **날짜는 `_at` (시각) 또는 `_date` (날짜)**: `created_at`, `birth_date`

### 관계
- **외래키: `{참조테이블단수}_id`**: `user_id`, `order_id`
- **조인 테이블: `{A}_{B}`**: `user_roles`, `post_tags`

## 2. 기본키 설계

### 선택지
| 방식 | 장점 | 단점 |
|------|------|------|
| Auto Increment (BIGINT) | 간단, 인덱스 효율 | 분산 환경 취약, 순서 노출 |
| UUID v4 | 분산 환경 OK, 추측 불가 | 인덱스 비효율, 가독성 낮음 |
| UUID v7 / ULID | 시간순 정렬, 분산 OK | 비교적 신기술 |
| 복합키 | 자연스러운 표현 | 외래키 복잡, 성능 이슈 |

### 원칙
- **대부분 경우 BIGINT auto increment 충분**
- 외부 노출되는 ID는 UUID 또는 별도 public_id 고려
- 복합키는 조인 테이블 외엔 지양
- 자연키(이메일, 주민번호 등) 기본키로 쓰지 말 것

## 3. 데이터 타입

### 문자열
| 타입 | 용도 |
|------|------|
| VARCHAR(n) | 가변 길이 (일반적) |
| CHAR(n) | 고정 길이 (국가 코드 등) |
| TEXT | 긴 텍스트 (본문, 설명) |

- VARCHAR 길이는 실제 최대 + 여유 (이메일 255, 이름 100 등)
- 이모지 저장 시 `utf8mb4` (MySQL)

### 숫자
| 타입 | 범위 | 용도 |
|------|------|------|
| INT | ~21억 | 일반 카운트, ID |
| BIGINT | ~9京 | 대용량 ID, 금액 |
| DECIMAL(p,s) | 정밀 | 금액, 환율 |
| FLOAT/DOUBLE | 부정확 | 과학 계산 (금액 금지) |

**중요**: 금액은 반드시 `DECIMAL` 또는 BIGINT(최소 단위, 원/센트).

### 날짜/시간
| 타입 | 용도 |
|------|------|
| TIMESTAMP | UTC 기반 시각 (권장) |
| DATETIME | 타임존 없는 시각 |
| DATE | 날짜만 |
| TIME | 시간만 |

- **TIMESTAMP WITH TIME ZONE 권장** (PostgreSQL)
- 서버는 UTC, 표시할 때 변환
- `created_at`, `updated_at` 은 거의 필수

### Boolean
- PostgreSQL: `BOOLEAN`
- MySQL: `TINYINT(1)` (BOOLEAN은 alias)

### JSON
- 구조 자주 바뀌거나 스키마리스 필요할 때
- **남용 주의**: 관계로 풀 수 있으면 관계로
- 인덱싱 제한 있음 (PostgreSQL의 JSONB는 지원)

## 4. 제약조건 (Constraints)

### NOT NULL
- **기본은 NOT NULL**
- NULL 의미가 명확할 때만 허용 (예: `deleted_at` — 삭제 안 됨)
- NULL은 비교/집계에서 예외 처리 필요

### UNIQUE
- 이메일, 전화번호 등 자연 유일성
- 복합 UNIQUE 가능: `UNIQUE(user_id, product_id)`

### FOREIGN KEY
- **참조 무결성 보장**: DB 레벨에서 잘못된 참조 방지
- **삭제 전략**:
  - `CASCADE`: 부모 삭제 시 자식도 삭제 (주의)
  - `RESTRICT`: 자식 있으면 부모 삭제 불가
  - `SET NULL`: 자식의 FK를 NULL로
  - `NO ACTION`: 기본 (거의 RESTRICT와 동일)

### CHECK
- 값 범위 제약: `CHECK (age >= 0)`
- ENUM 대안: `CHECK (status IN ('active', 'inactive'))`

## 5. 인덱스 전략

### 언제 만드나
- **WHERE 절에 자주 쓰는 컬럼**
- **JOIN 조건 컬럼** (대부분 FK)
- **ORDER BY, GROUP BY 컬럼**
- **UNIQUE 제약 (자동 인덱스 생성)**

### 언제 안 만드나
- **카디널리티 낮은 컬럼** (성별, bool 등) — 의미 없음
- **자주 바뀌는 컬럼** — 인덱스 업데이트 비용
- **작은 테이블** — 풀스캔이 빠를 수 있음

### 복합 인덱스
- **순서 중요**: `(user_id, status)` != `(status, user_id)`
- **선택도 높은 것 먼저**
- **가장 좌측 접두어 규칙**: `(a, b, c)` 인덱스는 `(a)`, `(a, b)`, `(a, b, c)` 쿼리에 사용

### 예시
```sql
-- 사용자의 최근 주문 조회가 많다면
CREATE INDEX idx_orders_user_created 
  ON orders(user_id, created_at DESC);
```

## 6. 정규화 vs 비정규화

### 정규화 (기본)
- **1NF**: 원자값, 반복 그룹 제거
- **2NF**: 부분 함수 종속 제거
- **3NF**: 이행 함수 종속 제거
- **대부분 3NF까지**

### 비정규화 고려
- **조인이 성능 병목**일 때
- **자주 변하지 않는 집계값** (예: `user.post_count`)
- **Write가 드물고 Read가 많은 경우**

### 원칙
- **먼저 정규화, 측정 후 비정규화**
- 비정규화 시 일관성 유지 전략 필수 (트리거, 이벤트, 배치)
- "혹시 나중에 빠를까봐" 선제적 비정규화 금지

## 7. 감사 컬럼 (Audit)

### 표준 컬럼
```sql
created_at   TIMESTAMP NOT NULL DEFAULT NOW(),
updated_at   TIMESTAMP NOT NULL DEFAULT NOW(),
created_by   BIGINT,              -- 생성자
updated_by   BIGINT,              -- 수정자
```

### 소프트 삭제
```sql
deleted_at   TIMESTAMP NULL,      -- NULL이면 살아있음
deleted_by   BIGINT NULL
```

### 원칙
- 전체 테이블에 일관 적용 (팀 규칙)
- `updated_at` 자동 갱신 (트리거 또는 ORM)
- 소프트 삭제 쓸 거면 모든 쿼리에 `WHERE deleted_at IS NULL` 필요
- 규제 대응(회계, 개인정보)은 소프트 삭제 필수일 수 있음

## 8. 이력/버전 관리

### 방법들
| 방법 | 설명 | 적합한 경우 |
|------|------|-------------|
| 히스토리 테이블 | `users_history` 별도 | 변경 감사 필요 |
| 버전 컬럼 | `version` + `is_current` | 문서/계약 |
| 이벤트 소싱 | 이벤트만 저장 | 복잡한 도메인 |

### 예시: 히스토리 테이블
```sql
-- 원본
CREATE TABLE contracts (
  id BIGINT PRIMARY KEY,
  title VARCHAR(200),
  status VARCHAR(20),
  updated_at TIMESTAMP
);

-- 히스토리
CREATE TABLE contracts_history (
  history_id BIGINT PRIMARY KEY,
  contract_id BIGINT NOT NULL,
  title VARCHAR(200),
  status VARCHAR(20),
  changed_at TIMESTAMP,
  changed_by BIGINT,
  change_type VARCHAR(10)  -- INSERT/UPDATE/DELETE
);
```

## 9. 마이그레이션

### 원칙
- **되돌릴 수 있게**: up + down 스크립트
- **Breaking change는 단계적**:
  1. 새 컬럼 추가 (NULL 허용)
  2. 앱 코드 양쪽 다 쓰도록 배포
  3. 데이터 백필
  4. NOT NULL 제약 추가
  5. 구 컬럼 제거 (별도 마이그레이션)
- **대용량 테이블 주의**: `ALTER TABLE` 락, 온라인 DDL 고려

### 도구
- Flyway, Liquibase (SQL 기반)
- ORM 내장 마이그레이션 (Django, Rails)
- 원칙: **프로덕션에서 수동 DDL 금지, 항상 마이그레이션 스크립트로**

## 10. 공통 체크리스트

DB 스키마 설계/리뷰 시 확인:

- [ ] 테이블/컬럼 네이밍 규칙 일관성 있는가?
- [ ] 기본키 선택이 용도에 맞는가?
- [ ] NOT NULL 제약이 기본인가?
- [ ] 외래키 관계와 삭제 전략이 명시됐는가?
- [ ] 자주 쿼리하는 컬럼에 인덱스 있는가?
- [ ] 불필요한 인덱스는 없는가?
- [ ] 감사 컬럼(`created_at` 등) 있는가?
- [ ] 금액/정밀 계산에 FLOAT 쓰지 않았는가?
- [ ] 날짜/시간이 타임존 고려됐는가?
- [ ] 마이그레이션이 되돌릴 수 있는가?
- [ ] 대용량 테이블 DDL 영향 고려했는가?

## 11. 안티패턴

### 피해야 할 것
- **EAV 패턴 남용** (Entity-Attribute-Value): 동적 속성 필요할 때만
- **모든 걸 JSON 컬럼에**: 스키마 의미 사라짐
- **외래키 없는 "논리적" 관계만**: 데이터 무결성 깨짐
- **인덱스 없는 검색 컬럼**
- **인덱스 과다**: Write 성능 저하
- **`VARCHAR(255)` 남발**: 의미 있는 크기로
- **`status` VARCHAR 자유 입력**: ENUM 또는 CHECK 필수
- **플래그 컬럼 범람**: `is_a`, `is_b`, `is_c` → 상태 설계 재검토

## 12. 성능 팁

### 일반 원칙
- **EXPLAIN / EXPLAIN ANALYZE** 습관화
- **N+1 쿼리 경계**: JOIN, 배치 로딩
- **페이지네이션은 커서 방식 고려** (대용량)
- **집계 캐싱**: Materialized View, 정기 배치
- **파티셔닝**: 시계열, 대용량 이력

### 쿼리 최적화 순서
1. 인덱스 확인 (EXPLAIN)
2. 쿼리 리팩토링 (불필요한 JOIN, SELECT * 제거)
3. 스키마 조정 (비정규화 검토)
4. 캐싱 도입
5. 하드웨어/분산

## 예외 상황

일반 원칙으로 해결 안 되는 상황:
- **NoSQL 선택**: 스키마리스, 수평 확장, 특수 자료 구조 필요 시
- **시계열 DB**: TimescaleDB, InfluxDB — 메트릭, 로그
- **그래프 DB**: Neo4j — 복잡한 관계 탐색
- **검색**: Elasticsearch — 전문 검색, 복잡한 필터
- **지리정보**: PostGIS — 공간 쿼리

용도에 맞는 저장소 선택. "하나로 다 하려 하지 말 것."
