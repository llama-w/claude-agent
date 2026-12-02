> 참고 자료 (v1 스킬 `python-exception-handling` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: FastAPI의 전역 예외 처리 및 커스텀 예외 계층 설계. Java의 BusinessException + GlobalExceptionHandler 패턴을 Python에 적용. 라우터에서 HTTPException 직접 raise 금지, 도메인별 커스텀 예외 + @app.exception_handler 로 전역 처리. 에러 응답 형식 통일, 로깅 표준화. 새 예외 정의, 전역 핸들러 등록, 에러 처리 리팩토링 시 사용.

# Python Exception Handling Pattern (LLAMA Style)

Java의 `BusinessException` + `GlobalExceptionHandler` 패턴을 FastAPI 에 적용한 예외 처리 설계.

## 1. 기본 원칙

### Java 철학 계승

| Java | Python |
|------|--------|
| `BusinessException` 상속 | `BusinessException` 상속 |
| `GlobalExceptionHandler` | `@app.exception_handler()` |
| `@ControllerAdvice` | FastAPI 내장 |
| HTTP 상태 매핑 | 커스텀 예외에 `status_code` 속성 |

### 핵심 규칙
- **라우터에서 `HTTPException` 직접 raise 금지** — 커스텀 예외만
- **도메인별 예외 클래스 분리**
- **에러 응답은 `ResponseSchema` 로 통일**
- **스택 트레이스는 로그에만, 응답엔 노출 금지**

## 2. 예외 계층 설계

### 디렉토리 구조

```
app/
├── core/
│   └── exceptions/
│       ├── __init__.py
│       ├── base.py              # BusinessException (최상위)
│       └── handlers.py          # 전역 핸들러 등록
│
└── api/
    └── simulation/
        └── exceptions.py        # 도메인별 예외
```

### 최상위 예외 (base.py)

```python
# app/core/exceptions/base.py
class BusinessException(Exception):
    """모든 비즈니스 예외의 최상위 클래스."""
    
    def __init__(
        self,
        code: str,
        message: str,
        status_code: int = 400,
    ):
        super().__init__(message)
        self.code = code
        self.message = message
        self.status_code = status_code
    
    def __repr__(self) -> str:
        return f"<{self.__class__.__name__}(code={self.code}, status={self.status_code})>"


class ValidationException(BusinessException):
    """검증 실패 (422)."""
    
    def __init__(self, code: str, message: str):
        super().__init__(code=code, message=message, status_code=422)


class NotFoundException(BusinessException):
    """리소스 없음 (404)."""
    
    def __init__(self, code: str, message: str):
        super().__init__(code=code, message=message, status_code=404)


class ConflictException(BusinessException):
    """상태 충돌 (409)."""
    
    def __init__(self, code: str, message: str):
        super().__init__(code=code, message=message, status_code=409)


class UnauthorizedException(BusinessException):
    """인증 필요 (401)."""
    
    def __init__(self, message: str = "인증이 필요합니다"):
        super().__init__(code="UNAUTHORIZED", message=message, status_code=401)


class ForbiddenException(BusinessException):
    """권한 없음 (403)."""
    
    def __init__(self, message: str = "권한이 없습니다"):
        super().__init__(code="FORBIDDEN", message=message, status_code=403)
```

### 도메인별 예외 (exceptions.py)

```python
# app/api/simulation/exceptions.py
from app.core.exceptions.base import NotFoundException, ConflictException, ValidationException


class SimulationNotFoundException(NotFoundException):
    def __init__(self, sim_id: int):
        super().__init__(
            code="SIMULATION_NOT_FOUND",
            message=f"시뮬레이션을 찾을 수 없습니다 (id={sim_id})",
        )
        self.sim_id = sim_id


class SimulationNotCompletedException(ConflictException):
    def __init__(self, sim_id: int, current_status: str):
        super().__init__(
            code="SIMULATION_NOT_COMPLETED",
            message=f"시뮬레이션이 아직 완료되지 않았습니다 (현재: {current_status})",
        )
        self.sim_id = sim_id
        self.current_status = current_status


class InvalidRasterException(ValidationException):
    def __init__(self, filename: str, reason: str):
        super().__init__(
            code="INVALID_RASTER",
            message=f"래스터 파일 오류: {filename} - {reason}",
        )


class ResultFileNotFoundException(NotFoundException):
    def __init__(self, file_key: str):
        super().__init__(
            code="RESULT_FILE_NOT_FOUND",
            message=f"결과 파일을 찾을 수 없습니다 (key={file_key})",
        )
```

## 3. 전역 핸들러 등록 (handlers.py)

```python
# app/core/exceptions/handlers.py
import logging
from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.core.exceptions.base import BusinessException
from app.core.schemas.response import ResponseSchema

logger = logging.getLogger(__name__)


def register_exception_handlers(app: FastAPI) -> None:
    """FastAPI 앱에 전역 예외 핸들러 등록."""

    @app.exception_handler(BusinessException)
    async def business_exception_handler(
        request: Request, exc: BusinessException
    ) -> JSONResponse:
        """커스텀 비즈니스 예외 처리."""
        logger.warning(
            "Business exception: code=%s, message=%s, path=%s",
            exc.code, exc.message, request.url.path,
        )
        return JSONResponse(
            status_code=exc.status_code,
            content=ResponseSchema.error(exc.code, exc.message).model_dump(),
        )

    @app.exception_handler(RequestValidationError)
    async def validation_exception_handler(
        request: Request, exc: RequestValidationError
    ) -> JSONResponse:
        """Pydantic 검증 실패 처리."""
        errors = []
        for error in exc.errors():
            field = ".".join(str(x) for x in error["loc"][1:])
            errors.append({"field": field, "message": error["msg"]})
        
        logger.warning("Validation failed: path=%s, errors=%s", request.url.path, errors)
        return JSONResponse(
            status_code=422,
            content=ResponseSchema(
                code="VALIDATION_ERROR",
                message="요청 검증에 실패했습니다",
                data={"errors": errors},
            ).model_dump(),
        )

    @app.exception_handler(StarletteHTTPException)
    async def http_exception_handler(
        request: Request, exc: StarletteHTTPException
    ) -> JSONResponse:
        """기타 HTTP 예외 (외부 라이브러리 등)."""
        logger.warning(
            "HTTP exception: status=%s, detail=%s, path=%s",
            exc.status_code, exc.detail, request.url.path,
        )
        return JSONResponse(
            status_code=exc.status_code,
            content=ResponseSchema.error(
                code=f"HTTP_{exc.status_code}",
                message=str(exc.detail),
            ).model_dump(),
        )

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(
        request: Request, exc: Exception
    ) -> JSONResponse:
        """최후의 보루 - 예상 못한 예외."""
        logger.exception(
            "Unhandled exception: path=%s, error=%s",
            request.url.path, str(exc),
        )
        return JSONResponse(
            status_code=500,
            content=ResponseSchema.error(
                code="INTERNAL_ERROR",
                message="서버 오류가 발생했습니다",
            ).model_dump(),
        )
```

## 4. main.py 에서 등록

```python
# main.py
from fastapi import FastAPI

from app.core.exceptions.handlers import register_exception_handlers


app = FastAPI(title="...", root_path="/landslide")

# 예외 핸들러 등록
register_exception_handlers(app)

# 라우터 등록
from app.api.simulation.router import router as simulation_router
app.include_router(simulation_router)
```

## 5. 사용 예시

### Router에서

```python
# app/api/simulation/router.py
from app.api.simulation.exceptions import (
    SimulationNotFoundException,
    SimulationNotCompletedException,
    ResultFileNotFoundException,
)

@router.get("/{sim_id}")
async def get_simulation(sim_id: int, db: AsyncSession = Depends(get_db)):
    sim = await service.get_simulation(db, sim_id)
    # service 에서 이미 NotFoundException raise 했다면 여기까진 못 옴
    return ResponseSchema.success(SimulationResponse.from_model(sim))


@router.get("/{sim_id}/download/{file_key}")
async def download_result(sim_id: int, file_key: str, db: AsyncSession = Depends(get_db)):
    sim = await service.get_simulation(db, sim_id)
    
    if sim.status != "completed":
        raise SimulationNotCompletedException(sim_id, sim.status)
    
    file_path = getattr(sim, f"{file_key}_path", None)
    if not file_path or not Path(file_path).exists():
        raise ResultFileNotFoundException(file_key)
    
    return FileResponse(path=file_path, filename=Path(file_path).name)
```

### Service에서

```python
# app/api/simulation/service.py
from app.api.simulation.exceptions import (
    SimulationNotFoundException,
    InvalidRasterException,
)


async def get_simulation(db: AsyncSession, sim_id: int) -> SimulationModel:
    sim = await repository.select_by_id(db, sim_id)
    if sim is None:
        raise SimulationNotFoundException(sim_id)
    return sim


async def validate_raster_file(filename: str) -> None:
    valid_extensions = [".tif", ".tiff", ".asc"]
    if not any(filename.lower().endswith(ext) for ext in valid_extensions):
        raise InvalidRasterException(
            filename=filename,
            reason=f"지원 확장자: {', '.join(valid_extensions)}",
        )
```

## 6. 에러 응답 형식 (표준)

### 비즈니스 예외
```json
HTTP 404 Not Found
{
    "code": "SIMULATION_NOT_FOUND",
    "data": null,
    "message": "시뮬레이션을 찾을 수 없습니다 (id=123)"
}
```

### 검증 실패
```json
HTTP 422 Unprocessable Entity
{
    "code": "VALIDATION_ERROR",
    "data": {
        "errors": [
            {"field": "alpha_angle", "message": "Input should be greater than or equal to 0"},
            {"field": "exponent", "message": "Input should be greater than or equal to 1"}
        ]
    },
    "message": "요청 검증에 실패했습니다"
}
```

### 서버 오류
```json
HTTP 500 Internal Server Error
{
    "code": "INTERNAL_ERROR",
    "data": null,
    "message": "서버 오류가 발생했습니다"
}
```

## 7. 로깅 원칙

### 로그 레벨

| 레벨 | 상황 |
|------|------|
| `DEBUG` | 개발 시 상세 추적 |
| `INFO` | 주요 이벤트 (요청 수신, 작업 완료) |
| `WARNING` | 복구 가능한 문제 (비즈니스 예외, 검증 실패) |
| `ERROR` | 즉시 조치 필요 (DB 오류, 외부 API 실패) |
| `CRITICAL` | 시스템 장애 |

### 예외와 로그 레벨 매핑

```python
# 비즈니스 예외 → WARNING
@app.exception_handler(BusinessException)
async def business_handler(request, exc):
    logger.warning("Business: %s - %s", exc.code, exc.message)
    return ...

# 예상 못한 예외 → ERROR + 스택 트레이스
@app.exception_handler(Exception)
async def unhandled_handler(request, exc):
    logger.exception("Unhandled: %s", str(exc))  # exception() = ERROR + traceback
    return ...
```

### 로깅 금지 사항

```python
# ❌ 민감 정보 로깅
logger.info(f"User login: {user.password}")  # 절대 금지

# ❌ 토큰/키 로깅
logger.debug(f"Request: headers={request.headers}")  # Authorization 포함 위험

# ❌ 개인 정보 로깅
logger.info(f"User: {user.email}, {user.phone}, {user.address}")
```

### 권장 로깅 패턴

```python
# 구조화 로깅 (필드 분리)
logger.info(
    "Simulation created: id=%d, user=%s, params=%s",
    sim.id,
    sim.rgtr_id,
    params.model_dump_json(),
)

# 예외 객체 통째로
try:
    await external_api_call()
except ExternalAPIError as e:
    logger.error("External API failed", exc_info=e)
    raise BusinessException(...)
```

## 8. 체크리스트

예외 처리 코드 작성/리뷰 시 확인:

### 예외 정의
- [ ] `BusinessException` 상속하는가?
- [ ] `code`, `message`, `status_code` 명확한가?
- [ ] 도메인별 파일에 정의됐는가?

### 핸들러
- [ ] `register_exception_handlers()` 가 main.py 에서 호출되는가?
- [ ] `BusinessException` 핸들러 있는가?
- [ ] `RequestValidationError` 핸들러 있는가?
- [ ] `Exception` 최후 핸들러 있는가 (누락 방지)?
- [ ] 모든 응답이 `ResponseSchema` 형식인가?

### 라우터/서비스
- [ ] `HTTPException` 직접 raise 하지 않는가?
- [ ] 커스텀 예외만 사용하는가?
- [ ] 빈 try/except 없는가?
- [ ] 스택 트레이스가 응답에 노출 안 되는가?

### 로깅
- [ ] 민감 정보 로깅 안 하는가?
- [ ] 로그 레벨이 적절한가?
- [ ] 예외 전체 로깅 시 `exc_info` 또는 `logger.exception()` 사용?

## 9. 안티패턴

### 피해야 할 것

**1. 라우터에서 `HTTPException` 직접 사용**
```python
# 안 좋음: 예외가 분산됨
@router.get("/{id}")
async def get(id: int, db):
    sim = await repo.select_by_id(db, id)
    if sim is None:
        raise HTTPException(status_code=404, detail="없음")  # ❌
    if sim.status != "completed":
        raise HTTPException(status_code=409, detail="...")  # ❌

# 좋음: 커스텀 예외
@router.get("/{id}")
async def get(id: int, db):
    sim = await service.get_simulation(db, id)  # 없으면 SimulationNotFoundException
    if sim.status != "completed":
        raise SimulationNotCompletedException(id, sim.status)
```

**2. 빈 except**
```python
# 안 좋음: 에러 삼킴
try:
    await operation()
except:
    pass  # ❌ 침묵하는 에러

# 좋음: 로깅 + 적절한 처리
try:
    await operation()
except SpecificError as e:
    logger.error("Operation failed", exc_info=e)
    raise BusinessException(...)
```

**3. 일반 `Exception` 으로 잡기**
```python
# 안 좋음
try:
    ...
except Exception as e:
    raise HTTPException(500, str(e))  # ❌ 구체 타입 없음

# 좋음: 구체 예외 타입
try:
    ...
except DatabaseError as e:
    logger.error("DB error", exc_info=e)
    raise BusinessException("DB_ERROR", "데이터베이스 오류")
except ExternalAPIError as e:
    logger.error("API error", exc_info=e)
    raise BusinessException("EXTERNAL_ERROR", "외부 서비스 오류")
```

**4. 스택 트레이스 응답에 노출**
```python
# 안 좋음
@app.exception_handler(Exception)
async def handler(request, exc):
    return JSONResponse(
        status_code=500,
        content={"error": str(exc), "traceback": traceback.format_exc()},  # ❌
    )

# 좋음: 로그에만
@app.exception_handler(Exception)
async def handler(request, exc):
    logger.exception("Unhandled")
    return JSONResponse(
        status_code=500,
        content=ResponseSchema.error("INTERNAL_ERROR", "서버 오류").model_dump(),
    )
```

**5. 전역 핸들러 등록 누락**
```python
# 안 좋음: main.py에서 핸들러 등록 안 함
app = FastAPI()
# register_exception_handlers(app) 누락
# → 커스텀 예외가 500 기본 에러로 처리됨

# 좋음
app = FastAPI()
register_exception_handlers(app)
```

**6. 민감 정보 에러 메시지 노출**
```python
# 안 좋음
raise BusinessException(
    code="DB_ERROR",
    message=f"SQL: {sql}, password was {password}",  # ❌ 민감 정보
)

# 좋음
logger.error("DB error: sql=%s", sql)  # 로그에만
raise BusinessException(code="DB_ERROR", message="데이터베이스 오류")
```

## 10. 전체 플로우 예시

```
사용자 요청 GET /api/v1/simulations/999
  ↓
Router: service.get_simulation(db, 999)
  ↓
Service: repository.select_by_id(db, 999)
  ↓
Repository: None 반환
  ↓
Service: SimulationNotFoundException(999) raise
  ↓
Router: 예외 전파 (catch 안 함)
  ↓
@app.exception_handler(BusinessException): 포착
  ↓
로그: WARNING "Business: SIMULATION_NOT_FOUND - 시뮬레이션을 찾을 수 없습니다 (id=999)"
  ↓
응답: HTTP 404
  {
    "code": "SIMULATION_NOT_FOUND",
    "data": null,
    "message": "시뮬레이션을 찾을 수 없습니다 (id=999)"
  }
```

---

## 핵심 철학 요약

1. **`BusinessException` 계층** = Java 의 비즈니스 예외
2. **도메인별 예외 파일 분리** (`exceptions.py`)
3. **`register_exception_handlers()`** = Java 의 `GlobalExceptionHandler`
4. **라우터에서 HTTPException 금지** — 커스텀 예외만
5. **에러 응답 형식 통일** (`ResponseSchema`)
6. **스택 트레이스는 로그에만**
7. **민감 정보 로깅/노출 금지**
