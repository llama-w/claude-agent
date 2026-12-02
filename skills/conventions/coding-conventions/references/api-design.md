> 참고 자료 (v1 스킬 `api-design` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: REST API 엔드포인트를 설계하거나 리뷰할 때 사용. 리소스 네이밍, HTTP 메서드 선택, 상태 코드, 요청/응답 형식, 페이지네이션, 필터링, 에러 응답, 버저닝 등을 다룰 때 트리거. 새 API 추가, 기존 API 리팩토링, API 스펙 검토 상황 모두 포함.

# REST API Design Principles

백엔드 개발 시 REST API를 설계하고 리뷰하기 위한 원칙.

## 1. 리소스 네이밍

### 규칙
- **복수형 명사 사용**: `/users`, `/orders` (not `/user`, `/order`)
- **소문자 + 하이픈**: `/user-profiles` (not `/userProfiles`, `/user_profiles`)
- **동사 금지**: `/users/123` (not `/getUser/123`)
- **계층 표현**: `/users/{userId}/orders`

### 리소스 vs 액션
- 리소스 중심: `/orders/{id}/cancel` → `POST /orders/{id}/cancellations`
- 상태 변경은 서브 리소스로 표현

## 2. HTTP 메서드

| 메서드 | 용도 | 멱등성 | 요청 본문 |
|--------|------|--------|-----------|
| GET | 조회 | O | X |
| POST | 생성 | X | O |
| PUT | 전체 교체 | O | O |
| PATCH | 부분 수정 | X | O |
| DELETE | 삭제 | O | X |

**멱등성 체크**: 같은 요청을 여러 번 보내도 결과가 동일해야 하는가?

## 3. HTTP 상태 코드

### 자주 쓰는 것들
- **200 OK**: 조회/수정 성공
- **201 Created**: 생성 성공 (Location 헤더에 새 리소스 URL)
- **204 No Content**: 삭제 성공, 응답 본문 없음
- **400 Bad Request**: 클라이언트 입력 오류
- **401 Unauthorized**: 인증 필요
- **403 Forbidden**: 권한 없음
- **404 Not Found**: 리소스 없음
- **409 Conflict**: 상태 충돌 (중복 생성 등)
- **422 Unprocessable Entity**: 검증 실패 (유효한 JSON이지만 비즈니스 규칙 위반)
- **500 Internal Server Error**: 서버 오류

### 구분 포인트
- 400 vs 422: 400은 요청 형식 자체가 잘못, 422는 형식은 맞지만 비즈니스 규칙 위반
- 401 vs 403: 401은 "너 누구?", 403은 "너 누군지 알지만 권한 없음"

## 4. 응답 형식

### 일관성 원칙
모든 응답은 동일한 구조 유지:

```json
{
  "data": { ... },
  "meta": { ... }
}
```

### 단일 리소스
```json
GET /users/123
{
  "data": {
    "id": 123,
    "name": "홍길동",
    "email": "hong@example.com"
  }
}
```

### 컬렉션
```json
GET /users?page=1&size=20
{
  "data": [ ... ],
  "meta": {
    "page": 1,
    "size": 20,
    "total": 150,
    "totalPages": 8
  }
}
```

## 5. 에러 응답

### 표준 형식
```json
{
  "error": {
    "code": "USER_NOT_FOUND",
    "message": "사용자를 찾을 수 없습니다",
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
- `code`는 불변 식별자 (클라이언트가 분기 처리용)
- `message`는 사람이 읽는 메시지 (변경 가능)
- `details`는 필드별 검증 에러 등 부가 정보
- HTTP 상태 코드와 일관성 유지

## 6. 페이지네이션

### 오프셋 기반 (일반적)
```
GET /users?page=2&size=20
```
- 장점: 직관적, 페이지 이동 가능
- 단점: 대용량 데이터 성능 저하

### 커서 기반 (대용량)
```
GET /users?cursor=eyJpZCI6MTAwfQ&size=20
```
- 장점: 성능 좋음, 실시간 데이터에 강함
- 단점: 특정 페이지 점프 불가

## 7. 필터링/정렬/검색

```
GET /users?status=active&role=admin     # 필터
GET /users?sort=createdAt,desc          # 정렬
GET /users?search=hong                  # 검색
GET /users?fields=id,name               # 필드 선택
```

## 8. 버저닝

### URL 방식 (권장)
```
/api/v1/users
/api/v2/users
```

### 헤더 방식
```
Accept: application/vnd.company.v1+json
```

**원칙**: Breaking change 있을 때만 버전 업. 하위 호환 되면 같은 버전 유지.

## 9. 공통 체크리스트

API 설계/리뷰 시 확인:

- [ ] 리소스가 명사 복수형인가?
- [ ] HTTP 메서드가 동작과 일치하는가?
- [ ] 상태 코드가 적절한가?
- [ ] 응답 형식이 다른 API와 일관되는가?
- [ ] 에러 응답 구조가 표준 형식인가?
- [ ] 페이지네이션 필요한 컬렉션에 적용됐는가?
- [ ] 인증/권한 체크가 있는가?
- [ ] 입력 검증이 있는가?
- [ ] 민감 정보가 응답에 노출되지 않는가?

## 10. 안티패턴

### 피해야 할 것
- `/api/getUserList`, `/api/saveUser` (동사 사용)
- `POST /users/delete/123` (DELETE 메서드 무시)
- 200 OK로 에러 응답 (`{"success": false}` 만 표시)
- 리소스마다 다른 응답 구조
- 페이지네이션 없는 대용량 컬렉션
- SQL 컬럼명 그대로 응답 노출

## 예외 상황

일반 원칙으로 해결 안 되는 상황:
- 복잡한 비즈니스 로직 → RPC 스타일 허용 고려 (`/orders/{id}:cancel`)
- 배치 작업 → `/batch` 엔드포인트 별도 설계
- 파일 업로드 → multipart/form-data
- 실시간 → WebSocket 또는 SSE 검토

이런 경우는 원칙을 맹목적으로 따르지 말고 상황에 맞게 판단.
