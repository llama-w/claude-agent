---
name: conventions-fastapi
description: Python / FastAPI (Pydantic v2, SQLAlchemy 2.0 async) 저장소에서 공통 설계 원칙(coding-conventions)을 어떻게 쓰는지 보여 주는 대응표. FastAPI 백엔드 코드를 쓰거나 고치거나 검증할 때 coding-conventions 다음에 읽는다. 세부 예시는 이 스킬의 references/ 에 있다.
---

# FastAPI 대응표

먼저 `coding-conventions`를 읽는다. 기존 코드가 이 표와 다르면 기존 코드를 따른다.

## 원칙 → FastAPI 모양

| 원칙 | FastAPI에서 |
|---|---|
| 계층 | `router.py` → `service.py` → `repository.py` |
| 규칙 함수 | 도메인 폴더의 `rules.py` (모듈 함수, FastAPI·DB import 없음) |
| 요청 변환 | Request 스키마 인스턴스 메서드 `to_model()` |
| 응답 변환 | Response 스키마 `@classmethod from_model(cls, m)` |
| 입력 검증 | Pydantic `Field(...)`, `field_validator`. `model_config = ConfigDict(from_attributes=True)` |
| 응답 모양 | 모든 응답을 `ResponseSchema[T]`로 감싼다. 목록은 `PageSchema[T]` |
| 예외 | 도메인별 `BusinessException` 하위 클래스 → `@app.exception_handler` 전역 처리. 라우터에서 `HTTPException`을 직접 raise 하지 않는다 |
| API 문서 | 도메인 폴더의 `docs.py`에 dict 상수(summary, description, responses). 라우터는 `**docs.CREATE_X`로 펼친다 |
| DB | SQLAlchemy 2.0 async, `Mapped[]` 타입 힌트. 세션은 의존성 주입 |
| 트랜잭션 | Service에서 `async with session.begin()` |
| 테스트 | pytest + pytest-asyncio, given-when-then 주석. rules·service 단위 테스트 우선 (repository는 가짜 객체로 대체) |

## 폴더 (기본)
```
app/
├── core/  (config, db, exceptions, response)
└── domains/{domain}/
    ├── router.py  docs.py  schemas.py
    ├── service.py  rules.py
    ├── repository.py  models.py
    └── exceptions.py
```

## 이름
- 파일·함수·변수는 snake_case, 클래스는 PascalCase.
- Repository 함수: `select_{domain}_list`, `select_{domain}`, `insert_{domain}`, `update_{domain}`, `delete_{domain}`(소프트 삭제).
- DB 컬럼·감사 컬럼은 저장소의 기존 이름을 따른다.

## 하지 말 것
- 라우터에 비즈니스 로직, 라우터에서 `HTTPException` 직접 raise.
- ORM 모델을 응답으로 그대로 반환.
- async 함수 안에서 동기 블로킹 호출 (동기 DB 드라이버, `requests`, `time.sleep`).
- f-string으로 SQL 만들기.

## 참고 자료 (필요할 때만 읽는다)
- `references/python-fastapi-router.md`: docs.py 분리, ResponseSchema 래핑
- `references/python-pydantic-schema.md`: `to_model()` / `from_model()`, Field 검증
- `references/python-sqlalchemy-async.md`: async Repository, `Mapped[]`, 소프트 삭제, 페이징
- `references/python-exception-handling.md`: BusinessException 계층, 전역 핸들러
- 공통: `../coding-conventions/references/`
