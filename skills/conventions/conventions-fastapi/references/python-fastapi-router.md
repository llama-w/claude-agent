> 참고 자료 (v1 스킬 `python-fastapi-router` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: FastAPI 라우터를 Java의 docs 분리 철학에 맞춰 깔끔하게 작성하는 패턴. Swagger 메타데이터(summary, description, status_code, responses)를 별도 docs.py 파일의 dict 상수로 분리하고, 라우터 함수는 얇게 유지. 모든 응답은 ResponseSchema[T]로 래핑. 새 FastAPI 라우터 작성, 기존 라우터 리팩토링, Swagger 문서화 개선 시 사용.

# FastAPI Router Pattern (LLAMA Python Style)

Java의 `docs` 인터페이스 분리 철학을 FastAPI에 적용한 라우터 작성 패턴.
**Swagger 메타데이터 분리 + 얇은 라우터 + 공통 응답 래핑**.

## 1. 기본 구조

```
app/api/{domain}/
├── __init__.py
├── docs.py                  # Swagger 메타데이터 dict 상수
├── router.py                # 얇은 라우터
├── schemas.py               # Pydantic Request/Response
├── service.py               # 비즈니스 로직
├── repository.py            # DB 접근
├── models.py                # SQLAlchemy 모델
└── exceptions.py            # 커스텀 예외
```

## 2. docs.py 작성 원칙

### 역할
- 각 엔드포인트의 Swagger 메타데이터를 **dict 상수**로 정의
- `summary`, `description`, `status_code`, `responses`, `response_description` 등
- 라우터가 `**dict` 로 unpacking 해서 사용

### 파일 구조

```python
# app/api/simulation/docs.py
"""
시뮬레이션 API 엔드포인트의 Swagger 메타데이터.

각 상수는 @router 데코레이터에 **unpacking 으로 전달된다.
"""

RUN_SIMULATION = {
    "summary": "FlowPy 시뮬레이션 실행",
    "description": """
DEM과 발원지 래스터를 업로드하여 FlowPy 시뮬레이션을 실행합니다.

**요청 즉시 202 응답을 반환하며, 시뮬레이션은 백그라운드에서 실행됩니다.**

**필수 파일**
- `dem_file`: 수치표고모델(DEM)
- `release_file`: 발원지 래스터

**선택 파일**
- `infra_file`: 인프라 래스터
- `forest_file`: 산림 래스터
""",
    "status_code": 202,
    "response_description": "시뮬레이션 등록 완료",
    "responses": {
        202: {"description": "시뮬레이션이 백그라운드에서 시작됨"},
        422: {"description": "파일 검증 실패 또는 파라미터 오류"},
    },
}


DOWNLOAD_RESULT = {
    "summary": "결과 파일 다운로드",
    "description": """
시뮬레이션 결과 래스터 파일(.tif)을 다운로드합니다.

`file_key`에 원하는 파일 종류를 지정하세요.

| file_key | 설명 |
|---|---|
| z_delta | 유동 에너지 높이 |
| flux | 흐름 플럭스 |
| cell_counts | 경로 밀도 |
""",
    "responses": {
        200: {"description": "파일 다운로드 성공"},
        404: {"description": "시뮬레이션 또는 파일 없음"},
        409: {"description": "시뮬레이션 미완료 상태"},
    },
}


LIST_SIMULATIONS = {
    "summary": "시뮬레이션 목록 조회",
    "description": "등록된 시뮬레이션을 최신순으로 반환합니다.",
}


GET_SIMULATION = {
    "summary": "시뮬레이션 상태 및 결과 조회",
    "description": "특정 시뮬레이션의 상태(pending/running/completed/error)와 결과 파일 경로를 반환합니다.",
    "responses": {
        200: {"description": "조회 성공"},
        404: {"description": "시뮬레이션 없음"},
    },
}


DELETE_SIMULATION = {
    "summary": "시뮬레이션 삭제",
    "description": "시뮬레이션 레코드와 결과 파일을 모두 삭제합니다.",
    "status_code": 204,
    "responses": {
        204: {"description": "삭제 성공"},
        404: {"description": "시뮬레이션 없음"},
    },
}
```

### description 작성 가이드

Triple-quoted string 으로 구조화:

```
간단한 한 줄 요약

**섹션 1**
- 내용

**섹션 2**
| 컬럼 | 설명 |
|---|---|
| ... | ... |

[사용 예시]
METHOD /path
```

## 3. router.py 작성 원칙

### 역할
- HTTP 엔드포인트 정의
- Service 호출
- 응답 래핑

### 작성 원칙
- **얇게 유지** — 비즈니스 로직 금지
- Swagger 메타데이터는 `docs.py` 에서 unpacking
- 응답은 `ResponseSchema[T]` 래핑
- 검증 실패/조회 실패는 **커스텀 예외 raise** (HTTPException 직접 사용 지양)

### 예시

```python
# app/api/simulation/router.py
from fastapi import APIRouter, Depends, File, UploadFile
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.simulation import docs, schemas, service
from app.api.simulation.exceptions import SimulationNotFoundException
from app.core.schemas.response import ResponseSchema
from app.db.session import get_db

router = APIRouter(prefix="/api/v1/simulations", tags=["simulations"])


@router.post(
    "/run",
    response_model=ResponseSchema[schemas.SimulationResponse],
    **docs.RUN_SIMULATION,
)
async def run_simulation(
    dem_file: UploadFile = File(..., description="[필수] DEM 래스터 — .tif / .asc"),
    release_file: UploadFile = File(..., description="[필수] 발원지 래스터"),
    infra_file: UploadFile | None = File(None, description="[선택] 인프라 래스터"),
    params: schemas.FlowPyParams = Depends(schemas.FlowPyParams.from_form),
    db: AsyncSession = Depends(get_db),
) -> ResponseSchema[schemas.SimulationResponse]:
    sim = await service.register_simulation(db, params, dem_file, release_file, infra_file)
    return ResponseSchema.success(schemas.SimulationResponse.from_model(sim))


@router.get(
    "/{sim_id}",
    response_model=ResponseSchema[schemas.SimulationResponse],
    **docs.GET_SIMULATION,
)
async def get_simulation(
    sim_id: int,
    db: AsyncSession = Depends(get_db),
) -> ResponseSchema[schemas.SimulationResponse]:
    sim = await service.get_simulation(db, sim_id)
    if sim is None:
        raise SimulationNotFoundException(sim_id)
    return ResponseSchema.success(schemas.SimulationResponse.from_model(sim))


@router.get(
    "/",
    response_model=ResponseSchema[schemas.SimulationListResponse],
    **docs.LIST_SIMULATIONS,
)
async def list_simulations(
    skip: int = 0,
    limit: int = 20,
    db: AsyncSession = Depends(get_db),
) -> ResponseSchema[schemas.SimulationListResponse]:
    total, items = await service.list_simulations(db, skip=skip, limit=limit)
    return ResponseSchema.success(
        schemas.SimulationListResponse(
            total=total,
            items=[schemas.SimulationResponse.from_model(item) for item in items],
        )
    )


@router.delete("/{sim_id}", **docs.DELETE_SIMULATION)
async def delete_simulation(
    sim_id: int,
    db: AsyncSession = Depends(get_db),
) -> None:
    sim = await service.get_simulation(db, sim_id)
    if sim is None:
        raise SimulationNotFoundException(sim_id)
    await service.delete_simulation(db, sim)
```

## 4. 공통 응답 래퍼 (ResponseSchema)

### 정의
```python
# app/core/schemas/response.py
from typing import Generic, TypeVar
from pydantic import BaseModel

T = TypeVar("T")


class ResponseSchema(BaseModel, Generic[T]):
    """모든 API 응답의 공통 래퍼."""

    code: str = "200"
    data: T | None = None
    message: str = "성공"

    @classmethod
    def success(cls, data: T | None = None, message: str = "성공") -> "ResponseSchema[T]":
        return cls(code="200", data=data, message=message)

    @classmethod
    def error(cls, code: str, message: str) -> "ResponseSchema[None]":
        return cls(code=code, data=None, message=message)
```

### 사용 원칙
- **모든 라우터 응답은 `ResponseSchema[T]` 로 래핑**
- `response_model=ResponseSchema[SimulationResponse]` 로 Swagger 타입 명시
- 에러 응답은 `GlobalExceptionHandler`에서 자동 래핑

### 페이징 응답
```python
# app/core/schemas/page.py
from typing import Generic, TypeVar, List
from pydantic import BaseModel

T = TypeVar("T")


class PageResponseSchema(BaseModel, Generic[T]):
    total: int
    total_pages: int
    items: List[T]

    @classmethod
    def of(cls, total: int, page_size: int, items: List[T]) -> "PageResponseSchema[T]":
        total_pages = (total + page_size - 1) // page_size
        return cls(total=total, total_pages=total_pages, items=items)
```

사용:
```python
@router.get("/", response_model=ResponseSchema[PageResponseSchema[schemas.SimulationResponse]])
async def list_simulations(...):
    total, items = await service.list_simulations(...)
    page = PageResponseSchema.of(total, page_size=20, items=[...])
    return ResponseSchema.success(page)
```

## 5. 파라미터 수집 패턴

### Form 데이터 → Pydantic 모델

Java의 `toVo()` 대응. Pydantic 모델의 classmethod 로 Form 수집:

```python
# app/api/simulation/schemas.py
from fastapi import Form
from pydantic import BaseModel, Field


class FlowPyParams(BaseModel):
    alpha_angle: float = Field(25.0, ge=0, le=90)
    exponent: int = Field(8, ge=1)
    flux_threshold: float = Field(0.0003, gt=0)
    max_z_delta: float = Field(8.0, gt=0)
    multiprocessing: bool = Field(False)

    @classmethod
    def from_form(
        cls,
        alpha_angle: float = Form(25.0, description="유동 정지 각도 (°)"),
        exponent: int = Form(8, description="확산 지수"),
        flux_threshold: float = Form(0.0003, description="최소 플럭스 임계값"),
        max_z_delta: float = Form(8.0, description="최대 운동에너지 높이 (m)"),
        multiprocessing: bool = Form(False, description="병렬 처리"),
    ) -> "FlowPyParams":
        return cls(
            alpha_angle=alpha_angle,
            exponent=exponent,
            flux_threshold=flux_threshold,
            max_z_delta=max_z_delta,
            multiprocessing=multiprocessing,
        )
```

라우터에서:
```python
params: FlowPyParams = Depends(FlowPyParams.from_form)
```

## 6. Endpoint 네이밍

### URL 패턴
```
GET    /api/v1/simulations              # 목록
POST   /api/v1/simulations              # 생성 (or /run 같은 동사)
GET    /api/v1/simulations/{id}         # 상세
PATCH  /api/v1/simulations/{id}         # 수정
DELETE /api/v1/simulations/{id}         # 삭제

# 서브 리소스
GET    /api/v1/simulations/{id}/results
POST   /api/v1/simulations/{id}/rerun
```

### `prefix` 활용
```python
router = APIRouter(prefix="/api/v1/simulations", tags=["simulations"])
```

### tags
- OpenAPI 문서 그룹핑
- 한글 tag 가능 (예: `tags=["시뮬레이션"]`)

## 7. 파일 업로드 패턴

```python
@router.post("/run", ...)
async def run_simulation(
    dem_file: UploadFile = File(..., description="DEM"),
    release_file: UploadFile = File(..., description="Release"),
    infra_file: UploadFile | None = File(None, description="Infra (선택)"),
):
    # 검증
    validate_raster_extension(dem_file.filename)
    validate_raster_extension(release_file.filename)
    if infra_file and infra_file.filename:
        validate_raster_extension(infra_file.filename)
    
    # Service로 위임
    sim = await service.register_simulation(
        db, params, dem_file, release_file, infra_file
    )
    return ResponseSchema.success(SimulationResponse.from_model(sim))
```

## 8. 체크리스트

라우터 작성/리뷰 시 확인:

- [ ] Swagger 메타데이터가 `docs.py` 에 분리됐는가?
- [ ] `@router.xxx(**docs.XXX)` 로 unpacking 사용했는가?
- [ ] 라우터 함수가 얇은가 (비즈니스 로직 없는가)?
- [ ] 모든 응답이 `ResponseSchema[T]` 로 래핑됐는가?
- [ ] `response_model` 명시했는가?
- [ ] Service/Repository 로 위임했는가?
- [ ] 커스텀 예외 사용 (HTTPException 직접 raise 지양)?
- [ ] Type hint 완전한가?
- [ ] async/await 올바른가?

## 9. 안티패턴

### 피해야 할 것

**1. 라우터에 긴 description 직접 작성**
```python
# 안 좋음: 라우터 파일이 description 폭탄
@router.post("/run", description="""
엄청 긴 description
...
수백 줄...
""")
async def run_simulation(...):
    ...

# 좋음: docs.py로 분리
@router.post("/run", **docs.RUN_SIMULATION)
async def run_simulation(...):
    ...
```

**2. 라우터에 비즈니스 로직**
```python
# 안 좋음
@router.post("/run")
async def run_simulation(...):
    if check_duplicate(...):  # 비즈니스 로직
        raise HTTPException(409)
    # DB 직접 조작
    db.add(sim)
    await db.commit()
    ...

# 좋음: Service로 위임
@router.post("/run")
async def run_simulation(...):
    sim = await service.register_simulation(...)
    return ResponseSchema.success(...)
```

**3. 응답 래핑 누락**
```python
# 안 좋음: 직접 반환
return SimulationResponse.model_validate(sim)

# 좋음: ResponseSchema 래핑
return ResponseSchema.success(SimulationResponse.from_model(sim))
```

**4. HTTPException 직접 raise**
```python
# 안 좋음: 라우터마다 에러 처리 분산
if sim is None:
    raise HTTPException(status_code=404, detail="시뮬레이션 없음")

# 좋음: 커스텀 예외 + 전역 핸들러
if sim is None:
    raise SimulationNotFoundException(sim_id)
```

**5. Type hint 없음**
```python
# 안 좋음
async def run_simulation(dem_file, release_file):
    ...

# 좋음
async def run_simulation(
    dem_file: UploadFile = File(...),
    release_file: UploadFile = File(...),
) -> ResponseSchema[SimulationResponse]:
    ...
```

**6. ORM 객체 직접 반환**
```python
# 안 좋음: SQLAlchemy 모델을 그대로 반환
return sim  # SimulationModel

# 좋음: Pydantic으로 변환
return ResponseSchema.success(SimulationResponse.from_model(sim))
```

## 10. 적용 범위

이 패턴은:
- REST API 엔드포인트
- Swagger 문서화 필요한 경우
- 팀 내 일관된 라우터 구조 유지

예외:
- WebSocket (`@app.websocket`)
- SSE (Server-Sent Events)
- GraphQL

---

## 핵심 철학 요약

1. **docs.py 에 dict 상수로 Swagger 메타데이터 분리**
2. **라우터는 얇게** (HTTP 어댑터 역할만)
3. **ResponseSchema[T] 로 응답 통일**
4. **커스텀 예외 + 전역 핸들러**
5. **Type hint 완전하게**

Java 의 `{Domain}Docs` 인터페이스 분리와 동일한 철학을 Python 스러운 방식으로 구현.
