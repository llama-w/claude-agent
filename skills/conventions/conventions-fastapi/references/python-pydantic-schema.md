> 참고 자료 (v1 스킬 `python-pydantic-schema` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: Pydantic 기반 Request/Response 스키마 작성. Java의 toVo/from 변환 패턴을 Python에 적용하여 Request 스키마는 to_model() 인스턴스 메서드, Response 스키마는 from_model() classmethod로 변환. Field 검증, model_config, Generic 타입 활용. 새 스키마 작성, 기존 스키마 리팩토링, ORM↔DTO 변환 시 사용.

# Pydantic Schema Pattern (LLAMA Python Style)

Java의 `toVo()` / `static from()` 변환 패턴을 Pydantic에 적용한 스키마 작성 원칙.

## 1. 객체 역할 (Java 대응)

| Java | Python | 역할 |
|------|--------|------|
| Request DTO | Request Schema | Controller/Router 입력 |
| Response DTO | Response Schema | Controller/Router 출력 |
| VO | SQLAlchemy Model | Service ↔ DB |

### 데이터 흐름
```
Request Schema  →  to_model()  →  SQLAlchemy Model  →  DB
                                         ↓
                                      Service
                                         ↓
                                SQLAlchemy Model
                                         ↓
                                    from_model()
                                         ↓
                                  Response Schema  →  Client
```

## 2. 파일 구조

### Python답게 한 파일에 (Java와 다름)

```
app/api/{domain}/
├── schemas.py          # 모든 Request/Response 한 파일
```

Java는 파일당 클래스 하나였지만, Python은 관련된 스키마를 **한 파일에 모으는 게 관례**.

### 파일이 너무 커지면 분리

```
app/api/{domain}/
└── schemas/
    ├── __init__.py     # re-export
    ├── request.py      # Request 전용
    └── response.py     # Response 전용
```

`__init__.py`:
```python
from .request import SimulationCreateRequest, FlowPyParams
from .response import SimulationResponse, SimulationListResponse
```

## 3. Request 스키마 (→ Model 변환)

### 패턴
- **인스턴스 메서드** `to_model()` 로 SQLAlchemy 모델 생성
- 필요한 추가 정보(예: `rgtr_id`)는 파라미터로 받음
- `Field()` 로 검증 제약

### 예시

```python
# app/api/simulation/schemas.py
from pydantic import BaseModel, Field

from app.api.simulation.models import SimulationModel


class FlowPyParams(BaseModel):
    """FlowPy 시뮬레이션 파라미터."""
    
    alpha_angle: float = Field(
        25.0, ge=0, le=90,
        description="유동 정지 각도 (°)",
        examples=[25.0],
    )
    exponent: int = Field(
        8, ge=1,
        description="확산 지수 (8=눈사태, 75=토석류)",
        examples=[8],
    )
    flux_threshold: float = Field(
        0.0003, gt=0,
        description="최소 플럭스 임계값",
    )
    max_z_delta: float = Field(
        8.0, gt=0,
        description="최대 운동에너지 높이 (m)",
    )
    multiprocessing: bool = Field(
        False,
        description="병렬 처리 여부",
    )


class SimulationCreateRequest(BaseModel):
    """시뮬레이션 등록 요청."""
    
    params: FlowPyParams
    
    def to_model(self, rgtr_id: str) -> SimulationModel:
        """Request → SQLAlchemy Model 변환. Java의 toVo()와 동일한 역할."""
        return SimulationModel(
            alpha_angle=self.params.alpha_angle,
            exponent=self.params.exponent,
            flux_threshold=self.params.flux_threshold,
            max_z_delta=self.params.max_z_delta,
            rgtr_id=rgtr_id,
            status="pending",
        )
```

### 원칙
- **Request 스키마가 자기 데이터를 알고 있으므로 변환 책임을 가짐**
- 인증 정보(user_id 등)는 Router에서 추출해 파라미터로 전달
- 필드 명시적 매핑 (실수 방지)

### Form 데이터 수집 (FastAPI 특화)

Form 데이터는 Pydantic 모델 바로 받을 수 없어서 classmethod 로 수집:

```python
from fastapi import Form

class FlowPyParams(BaseModel):
    alpha_angle: float = Field(25.0, ge=0, le=90)
    exponent: int = Field(8, ge=1)
    # ...
    
    @classmethod
    def from_form(
        cls,
        alpha_angle: float = Form(25.0, description="유동 정지 각도 (°)"),
        exponent: int = Form(8, description="확산 지수"),
        # ...
    ) -> "FlowPyParams":
        return cls(
            alpha_angle=alpha_angle,
            exponent=exponent,
            # ...
        )
```

라우터에서:
```python
params: FlowPyParams = Depends(FlowPyParams.from_form)
```

## 4. Response 스키마 (Model → 변환)

### 패턴
- **classmethod** `from_model(model)` 로 변환
- `model_config = {"from_attributes": True}` 설정 (ORM 호환)

### 예시

```python
from datetime import datetime
from pydantic import BaseModel

from app.api.simulation.models import SimulationModel


class SimulationResponse(BaseModel):
    """시뮬레이션 상세 응답."""
    
    id: int
    status: str
    
    # 등록 정보
    rgtr_id: str | None = None
    reg_dt: datetime
    
    # 실행 시간
    exec_start_dt: datetime | None = None
    exec_end_dt: datetime | None = None
    elapsed_sec: float | None = None
    
    # 입력 파라미터
    alpha_angle: float
    exponent: int
    flux_threshold: float
    max_z_delta: float
    
    # 결과 파일 경로
    result_dir: str | None = None
    z_delta_path: str | None = None
    flux_path: str | None = None
    
    error_message: str | None = None
    
    model_config = {"from_attributes": True}
    
    @classmethod
    def from_model(cls, model: SimulationModel) -> "SimulationResponse":
        """SQLAlchemy Model → Response 변환. Java의 static from()와 동일."""
        return cls.model_validate(model)


class SimulationListResponse(BaseModel):
    """시뮬레이션 목록 응답."""
    
    total: int
    items: list[SimulationResponse]
    
    @classmethod
    def from_models(cls, total: int, models: list[SimulationModel]) -> "SimulationListResponse":
        return cls(
            total=total,
            items=[SimulationResponse.from_model(m) for m in models],
        )
```

### 원칙
- **결과물(Response)이 자기 구조를 알고 있으므로 변환 책임**
- `model_validate()` 는 Pydantic v2 문법 (v1의 `from_orm()` 대체)
- 민감 정보(password 등) Response에 포함 금지

## 5. Field 검증 및 문서화

### 자주 쓰는 제약

```python
from pydantic import BaseModel, Field

class UserCreateRequest(BaseModel):
    # 숫자 범위
    age: int = Field(..., ge=0, le=150, description="나이")
    score: float = Field(0.0, ge=0, le=100)
    
    # 문자열 길이
    name: str = Field(..., min_length=1, max_length=100)
    
    # 정규식
    phone: str = Field(..., pattern=r"^010-\d{4}-\d{4}$")
    
    # 기본값
    status: str = Field("active", description="상태")
    
    # Optional (Python 3.10+)
    nickname: str | None = Field(None, max_length=50)
    
    # List 제약
    tags: list[str] = Field(default_factory=list, max_length=10)
    
    # Literal 타입 (enum 대체)
    role: Literal["admin", "user", "guest"] = "user"
```

### description & examples
```python
email: str = Field(
    ...,
    description="사용자 이메일",
    examples=["user@example.com"],
)
```

### 메시지 커스터마이징

Pydantic v2에선 `field_validator` 사용:

```python
from pydantic import BaseModel, Field, field_validator


class UserCreateRequest(BaseModel):
    email: str = Field(..., description="이메일")
    
    @field_validator("email")
    @classmethod
    def validate_email_domain(cls, v: str) -> str:
        if not v.endswith("@company.com"):
            raise ValueError("회사 이메일만 사용 가능합니다")
        return v
```

## 6. 공통 응답 래퍼 (Generic)

```python
# app/core/schemas/response.py
from typing import Generic, TypeVar
from pydantic import BaseModel

T = TypeVar("T")


class ResponseSchema(BaseModel, Generic[T]):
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

사용:
```python
@router.post("/run", response_model=ResponseSchema[SimulationResponse])
async def run_simulation(...) -> ResponseSchema[SimulationResponse]:
    return ResponseSchema.success(SimulationResponse.from_model(sim))
```

## 7. 페이징 응답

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
        total_pages = (total + page_size - 1) // page_size if total else 0
        return cls(total=total, total_pages=total_pages, items=items)
```

## 8. Update 스키마 특수 처리 (PATCH)

### 부분 수정 패턴
- `Optional` 필드로 선언 (null = "변경 안 함")
- Service에서 null 체크 후 기존 값 유지

```python
class SimulationUpdateRequest(BaseModel):
    """PATCH 방식 — null 필드는 수정 안 함."""
    
    alpha_angle: float | None = Field(None, ge=0, le=90)
    exponent: int | None = Field(None, ge=1)
    flux_threshold: float | None = Field(None, gt=0)
    max_z_delta: float | None = Field(None, gt=0)
    
    def apply_to_model(self, model: SimulationModel, mdfr_id: str) -> None:
        """null이 아닌 필드만 모델에 반영."""
        update_data = self.model_dump(exclude_unset=True)
        for field, value in update_data.items():
            setattr(model, field, value)
        model.mdfr_id = mdfr_id
```

`exclude_unset=True`: 명시적으로 전달된 필드만 포함 (기본값이 아닌 것).

## 9. Lombok 대응 (Pydantic의 자동 기능)

Java의 Lombok 대신 Pydantic이 자동으로:

| Java Lombok | Pydantic |
|-------------|----------|
| `@Getter` | 자동 (필드 직접 접근 또는 `.model_dump()`) |
| `@Setter` | 기본은 immutable. `model_config = {"frozen": False}` 로 변경 가능 |
| `@Builder` | `SimulationModel(alpha_angle=..., exponent=...)` 키워드 인자 |
| `@NoArgsConstructor` | 모든 필드가 default 있으면 자동 |
| `@AllArgsConstructor` | 자동 (키워드 인자) |

## 10. 체크리스트

스키마 작성/리뷰 시 확인:

### Request 스키마
- [ ] `Field()` 로 검증 제약 명시?
- [ ] `description` 있는가 (Swagger 문서화)?
- [ ] `examples` 있으면 좋음
- [ ] `to_model(extra_params)` 메서드 있는가?
- [ ] 필수값 `...` (Ellipsis), 선택값 기본값 명시?
- [ ] Form 데이터면 `classmethod from_form` 있는가?

### Response 스키마
- [ ] `model_config = {"from_attributes": True}` 있는가?
- [ ] `classmethod from_model(model)` 있는가?
- [ ] 민감 정보 제외됐는가?
- [ ] Optional 필드는 `| None = None` 명시?

### 일반
- [ ] Type hint 완전한가?
- [ ] 관련 스키마를 한 파일에 모았는가?
- [ ] `list[T]`, `dict[K, V]` Python 3.9+ 문법 사용?

## 11. 안티패턴

### 피해야 할 것

**1. 변환 로직 누락**
```python
# 안 좋음: 라우터에서 직접 모델 조립
@router.post("/run")
async def run(request: SimulationCreateRequest, ...):
    model = SimulationModel(
        alpha_angle=request.params.alpha_angle,
        exponent=request.params.exponent,
        # ... 필드 수동 매핑
    )

# 좋음: to_model() 메서드 사용
@router.post("/run")
async def run(request: SimulationCreateRequest, ...):
    model = request.to_model(rgtr_id="user01")
```

**2. ORM 모델 직접 반환**
```python
# 안 좋음
return sim  # SQLAlchemy 모델

# 좋음
return SimulationResponse.from_model(sim)
```

**3. Response에 전체 모델 덤프**
```python
# 안 좋음: 민감 정보 노출 가능
class UserResponse(BaseModel):
    # password, internal_flag 등 모든 필드 자동 포함
    model_config = {"from_attributes": True}
    
    # 모든 필드 선언 안 함

# 좋음: 노출할 필드만 명시
class UserResponse(BaseModel):
    id: int
    email: str
    name: str
    # password 등은 제외
```

**4. dict 로 반환**
```python
# 안 좋음: type safety 없음
return {"id": sim.id, "status": sim.status}

# 좋음: Pydantic 스키마
return SimulationResponse.from_model(sim)
```

**5. 검증 로직을 Router/Service에**
```python
# 안 좋음
@router.post("/")
async def create(data: dict):
    if not data.get("email"):
        raise HTTPException(422, "email 필수")
    if "@" not in data["email"]:
        raise HTTPException(422, "이메일 형식")

# 좋음: Pydantic으로 자동 검증
class CreateRequest(BaseModel):
    email: EmailStr = Field(..., description="이메일")

@router.post("/")
async def create(data: CreateRequest):
    # 여기 도달하면 이미 검증 완료
```

**6. 변환 메서드 이름 비일관**
```python
# 안 좋음: 프로젝트마다 다른 이름
def to_entity(self): ...
def create_model(self): ...
def build(self): ...

# 좋음: 프로젝트 전체 일관 (팀 규칙)
def to_model(self): ...
```

## 12. 네이밍 컨벤션

### 클래스
- Request: `{Domain}{Action}Request` (예: `SimulationCreateRequest`, `SimulationUpdateRequest`)
- Response: `{Domain}{Action}Response` (예: `SimulationResponse`, `SimulationListResponse`)
- 쿼리 파라미터: `{Domain}{Action}Query` (예: `SimulationListQuery`)

### 메서드
- Request → Model: `to_model(extra_params)` 인스턴스 메서드
- Model → Response: `from_model(model)` classmethod
- Form → Schema: `from_form(...)` classmethod
- PATCH 적용: `apply_to_model(model, extra_params)` 인스턴스 메서드

### 필드
- snake_case (Python 관례)
- DB 컬럼 매핑 시 SQLAlchemy 모델에서 alias 처리
- Boolean: `is_xxx`, `has_xxx`

---

## 핵심 철학 요약

1. **Request 스키마의 `to_model()`** = Java의 `toVo()`
2. **Response 스키마의 `classmethod from_model()`** = Java의 `static from()`
3. **Field + description** = Java의 `@Schema + @NotBlank` 조합
4. **Generic + TypeVar** = Java의 `<T>` 제네릭
5. **model_config = {"from_attributes": True}** = SQLAlchemy ORM 호환 필수
