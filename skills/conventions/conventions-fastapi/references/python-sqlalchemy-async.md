> 참고 자료 (v1 스킬 `python-sqlalchemy-async` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: SQLAlchemy 2.0 비동기(async) 기반 데이터 접근 계층 작성. Repository 패턴으로 Service와 DB 분리, async session 활용, Mapped[] 타입 힌트, soft delete, 페이징 처리. MyBatis처럼 명시적 쿼리 함수 네이밍 (select_xxx, insert_xxx). 새 Repository 작성, 복잡 쿼리 구현, 동적 필터링, 트랜잭션 관리 시 사용.

# SQLAlchemy Async Pattern (LLAMA Python Style)

Java의 MyBatis Mapper 패턴을 SQLAlchemy 2.0 async 로 구현한 데이터 접근 계층.
**Repository 레이어 분리 + async session + 명시적 쿼리 함수**.

## 1. 기본 구조

```
app/api/{domain}/
├── models.py               # SQLAlchemy 모델
├── repository.py           # DB 접근 함수 (Java의 Mapper)
└── service.py              # 비즈니스 로직

app/db/
├── base.py                 # Declarative Base
├── session.py              # async engine, session factory
└── __init__.py
```

### 데이터 흐름
```
Service  →  Repository (async 함수)  →  SQLAlchemy Model  →  DB
            (Model 반환)               (ORM 매핑)
```

## 2. SQLAlchemy 모델 (models.py)

### 작성 원칙
- **SQLAlchemy 2.0 문법** (`Mapped[]`, `mapped_column`)
- 모든 테이블에 감사 컬럼 (`reg_dt`, `mdfr_id`, `del_yn` 등)
- PK는 명시적 지정
- relationship 사용 시 `selectin` 로딩 고려

### 예시

```python
# app/api/simulation/models.py
from datetime import datetime

from sqlalchemy import String, Integer, Float, DateTime, Boolean, CHAR
from sqlalchemy.orm import Mapped, mapped_column
from sqlalchemy.sql import func

from app.db.base import Base


class SimulationModel(Base):
    """시뮬레이션 레코드."""
    
    __tablename__ = "simulation"
    
    # PK
    id: Mapped[int] = mapped_column(primary_key=True, autoincrement=True)
    
    # 상태
    status: Mapped[str] = mapped_column(String(20), default="pending", nullable=False)
    
    # 파라미터
    alpha_angle: Mapped[float] = mapped_column(Float, nullable=False)
    exponent: Mapped[int] = mapped_column(Integer, nullable=False)
    flux_threshold: Mapped[float] = mapped_column(Float, nullable=False)
    max_z_delta: Mapped[float] = mapped_column(Float, nullable=False)
    
    # 실행 시간
    exec_start_dt: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    exec_end_dt: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    elapsed_sec: Mapped[float | None] = mapped_column(Float, nullable=True)
    
    # 결과 경로
    result_dir: Mapped[str | None] = mapped_column(String(500), nullable=True)
    z_delta_path: Mapped[str | None] = mapped_column(String(500), nullable=True)
    flux_path: Mapped[str | None] = mapped_column(String(500), nullable=True)
    
    # 감사 컬럼 (표준)
    rgtr_id: Mapped[str] = mapped_column(String(50), nullable=False)
    reg_dt: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), nullable=False,
    )
    mdfr_id: Mapped[str | None] = mapped_column(String(50), nullable=True)
    mdfcn_dt: Mapped[datetime | None] = mapped_column(
        DateTime, onupdate=func.now(), nullable=True,
    )
    del_yn: Mapped[str] = mapped_column(CHAR(1), default="N", nullable=False)
    
    error_message: Mapped[str | None] = mapped_column(String(2000), nullable=True)
    
    def __repr__(self) -> str:
        return f"<SimulationModel(id={self.id}, status={self.status})>"
```

### 감사 컬럼 Mixin (선택)

재사용 가능하게 Mixin 으로 분리:

```python
# app/db/mixins.py
from datetime import datetime
from sqlalchemy import String, DateTime, CHAR
from sqlalchemy.orm import Mapped, mapped_column
from sqlalchemy.sql import func


class AuditMixin:
    """모든 테이블의 감사 컬럼."""
    
    rgtr_id: Mapped[str] = mapped_column(String(50), nullable=False)
    reg_dt: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), nullable=False,
    )
    mdfr_id: Mapped[str | None] = mapped_column(String(50), nullable=True)
    mdfcn_dt: Mapped[datetime | None] = mapped_column(
        DateTime, onupdate=func.now(), nullable=True,
    )
    del_yn: Mapped[str] = mapped_column(CHAR(1), default="N", nullable=False)
```

사용:
```python
class SimulationModel(Base, AuditMixin):
    __tablename__ = "simulation"
    id: Mapped[int] = mapped_column(primary_key=True)
    # ... 도메인 필드만
```

## 3. Repository 작성 (repository.py)

### 역할
- DB CRUD 전담
- **async 함수** 집합
- Service에서 호출
- 비즈니스 로직 없음

### 네이밍 컨벤션 (MyBatis 스타일)

| prefix | 용도 | 예시 |
|--------|------|------|
| `select_` | 조회 (단일) | `select_by_id` |
| `select_list_` | 조회 (다건) | `select_list`, `select_list_by_status` |
| `insert_` | 삽입 | `insert` |
| `update_` | 수정 | `update`, `update_status` |
| `delete_` | 삭제 (논리/물리) | `delete` (논리) |
| `count_` | 집계 | `count`, `count_by_status` |
| `exists_` | 존재 확인 | `exists_by_name` |

### 예시

```python
# app/api/simulation/repository.py
from datetime import datetime
from typing import Sequence

from sqlalchemy import select, update, func
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.simulation.models import SimulationModel


async def select_by_id(db: AsyncSession, sim_id: int) -> SimulationModel | None:
    """ID로 단일 조회. 소프트 삭제된 것 제외."""
    stmt = (
        select(SimulationModel)
        .where(SimulationModel.id == sim_id)
        .where(SimulationModel.del_yn == "N")
    )
    result = await db.execute(stmt)
    return result.scalar_one_or_none()


async def select_list(
    db: AsyncSession,
    skip: int = 0,
    limit: int = 20,
    status: str | None = None,
) -> Sequence[SimulationModel]:
    """페이징 + 필터 조회."""
    stmt = (
        select(SimulationModel)
        .where(SimulationModel.del_yn == "N")
    )
    
    if status:
        stmt = stmt.where(SimulationModel.status == status)
    
    stmt = stmt.order_by(SimulationModel.reg_dt.desc()).offset(skip).limit(limit)
    
    result = await db.execute(stmt)
    return result.scalars().all()


async def count(
    db: AsyncSession,
    status: str | None = None,
) -> int:
    """총 개수. select_list와 동일한 필터 조건."""
    stmt = (
        select(func.count(SimulationModel.id))
        .where(SimulationModel.del_yn == "N")
    )
    
    if status:
        stmt = stmt.where(SimulationModel.status == status)
    
    result = await db.execute(stmt)
    return result.scalar_one()


async def insert(db: AsyncSession, model: SimulationModel) -> SimulationModel:
    """신규 삽입. flush 로 ID 부여."""
    db.add(model)
    await db.flush()  # ID 생성 (commit은 Service에서)
    await db.refresh(model)
    return model


async def update_status(
    db: AsyncSession,
    sim_id: int,
    status: str,
    error_message: str | None = None,
) -> None:
    """상태 업데이트."""
    stmt = (
        update(SimulationModel)
        .where(SimulationModel.id == sim_id)
        .values(
            status=status,
            error_message=error_message,
            mdfcn_dt=datetime.utcnow(),
        )
    )
    await db.execute(stmt)


async def delete(db: AsyncSession, sim_id: int, mdfr_id: str) -> None:
    """논리 삭제."""
    stmt = (
        update(SimulationModel)
        .where(SimulationModel.id == sim_id)
        .where(SimulationModel.del_yn == "N")
        .values(
            del_yn="Y",
            mdfr_id=mdfr_id,
            mdfcn_dt=datetime.utcnow(),
        )
    )
    await db.execute(stmt)


async def exists_by_name(db: AsyncSession, name: str) -> bool:
    """이름 중복 체크."""
    stmt = (
        select(func.count(SimulationModel.id))
        .where(SimulationModel.name == name)
        .where(SimulationModel.del_yn == "N")
    )
    result = await db.execute(stmt)
    return result.scalar_one() > 0
```

### 원칙
- **모든 함수는 `async def`**
- **첫 파라미터는 항상 `db: AsyncSession`**
- **반환: 단건은 `Model | None`, 리스트는 `Sequence[Model]`, 개수는 `int`**
- **commit 하지 않음** — Service 가 트랜잭션 경계 관리

## 4. Session 설정

```python
# app/db/session.py
from collections.abc import AsyncGenerator
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.core.config import settings


engine = create_async_engine(
    settings.database_url,
    echo=settings.db_echo,
    pool_size=10,
    max_overflow=20,
)

async_session_factory = async_sessionmaker(
    engine,
    class_=AsyncSession,
    expire_on_commit=False,
)


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """FastAPI Depends 용 세션 생성."""
    async with async_session_factory() as session:
        try:
            yield session
            await session.commit()
        except Exception:
            await session.rollback()
            raise
        finally:
            await session.close()
```

### 중요 설정
- `expire_on_commit=False`: 커밋 후에도 객체 사용 가능 (FastAPI 응답에 중요)
- `pool_size`: 환경에 맞게 조정
- `echo=True`: 개발 시 SQL 로깅

## 5. Service 에서 Repository 사용

### 트랜잭션 경계는 Service

```python
# app/api/simulation/service.py
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.simulation import repository
from app.api.simulation.exceptions import (
    SimulationNotFoundException,
    DuplicateSimulationException,
)
from app.api.simulation.models import SimulationModel
from app.api.simulation.schemas import FlowPyParams


async def register_simulation(
    db: AsyncSession,
    params: FlowPyParams,
    rgtr_id: str,
) -> SimulationModel:
    """시뮬레이션 등록 (비즈니스 로직)."""
    
    # 1. 중복 체크
    if await repository.exists_by_name(db, params.name):
        raise DuplicateSimulationException(params.name)
    
    # 2. 모델 생성
    model = SimulationModel(
        alpha_angle=params.alpha_angle,
        exponent=params.exponent,
        flux_threshold=params.flux_threshold,
        max_z_delta=params.max_z_delta,
        rgtr_id=rgtr_id,
        status="pending",
    )
    
    # 3. 저장 (Repository 호출)
    saved = await repository.insert(db, model)
    
    # 4. commit 은 get_db() 가 처리
    return saved


async def get_simulation(db: AsyncSession, sim_id: int) -> SimulationModel:
    """단일 조회."""
    sim = await repository.select_by_id(db, sim_id)
    if sim is None:
        raise SimulationNotFoundException(sim_id)
    return sim


async def list_simulations(
    db: AsyncSession,
    skip: int = 0,
    limit: int = 20,
) -> tuple[int, Sequence[SimulationModel]]:
    """목록 + 총 개수."""
    total = await repository.count(db)
    items = await repository.select_list(db, skip=skip, limit=limit)
    return total, items


async def delete_simulation(db: AsyncSession, sim_id: int, mdfr_id: str) -> None:
    """논리 삭제."""
    sim = await repository.select_by_id(db, sim_id)
    if sim is None:
        raise SimulationNotFoundException(sim_id)
    await repository.delete(db, sim_id, mdfr_id)
```

### 핵심 원칙
- Service 가 여러 Repository 호출 가능
- 트랜잭션은 `get_db()` 에서 자동 관리 (try/except/commit/rollback)
- 수동 트랜잭션 필요하면 `async with db.begin()`

## 6. 관계 (Relationship) 처리

### 1:N 예시

```python
class LyrGrpModel(Base, AuditMixin):
    __tablename__ = "lyr_grp"
    
    lyr_grp_id: Mapped[str] = mapped_column(String(8), primary_key=True)
    lyr_grp_nm: Mapped[str] = mapped_column(String(100), nullable=False)
    
    # 1:N 관계
    members: Mapped[list["LyrGrpMemberModel"]] = relationship(
        back_populates="group",
        lazy="selectin",  # 기본적으로 함께 로드
    )


class LyrGrpMemberModel(Base, AuditMixin):
    __tablename__ = "lyr_grp_mbr"
    
    lyr_grp_id: Mapped[str] = mapped_column(
        String(8), ForeignKey("lyr_grp.lyr_grp_id"), primary_key=True,
    )
    lyr_id: Mapped[str] = mapped_column(String(8), primary_key=True)
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    
    group: Mapped["LyrGrpModel"] = relationship(back_populates="members")
```

### Loading 전략

| 전략 | 언제 쓰나 |
|------|-----------|
| `lazy="selectin"` | 기본값 추천, N+1 방지 |
| `lazy="joined"` | 1:1 관계에 좋음 |
| `lazy="raise"` | 명시적 eager 강제 |

### 명시적 eager 로딩 (Repository)

```python
from sqlalchemy.orm import selectinload

async def select_by_id_with_members(
    db: AsyncSession, group_id: str
) -> LyrGrpModel | None:
    stmt = (
        select(LyrGrpModel)
        .options(selectinload(LyrGrpModel.members))
        .where(LyrGrpModel.lyr_grp_id == group_id)
        .where(LyrGrpModel.del_yn == "N")
    )
    result = await db.execute(stmt)
    return result.scalar_one_or_none()
```

## 7. 동적 쿼리

### MyBatis의 `<if>` 대응

```python
async def select_list_by_filters(
    db: AsyncSession,
    status: str | None = None,
    created_after: datetime | None = None,
    name_contains: str | None = None,
    skip: int = 0,
    limit: int = 20,
) -> Sequence[SimulationModel]:
    stmt = select(SimulationModel).where(SimulationModel.del_yn == "N")
    
    # 동적 조건
    if status:
        stmt = stmt.where(SimulationModel.status == status)
    
    if created_after:
        stmt = stmt.where(SimulationModel.reg_dt >= created_after)
    
    if name_contains:
        stmt = stmt.where(SimulationModel.name.ilike(f"%{name_contains}%"))
    
    stmt = stmt.order_by(SimulationModel.reg_dt.desc()).offset(skip).limit(limit)
    
    result = await db.execute(stmt)
    return result.scalars().all()
```

### 여러 조건 OR
```python
from sqlalchemy import or_

stmt = select(Model).where(
    or_(
        Model.status == "pending",
        Model.status == "running",
    )
)
```

### IN 절
```python
stmt = select(Model).where(Model.id.in_([1, 2, 3]))
```

## 8. 페이징

### 오프셋 기반 (일반적)
```python
async def select_list(db, skip: int = 0, limit: int = 20):
    stmt = select(Model).offset(skip).limit(limit)
    # ...
```

### 커서 기반 (대용량)
```python
async def select_list_by_cursor(
    db,
    cursor_id: int | None = None,
    limit: int = 20,
):
    stmt = select(Model).order_by(Model.id.desc())
    if cursor_id:
        stmt = stmt.where(Model.id < cursor_id)
    stmt = stmt.limit(limit)
    # ...
```

## 9. 체크리스트

Repository 작성/리뷰 시 확인:

- [ ] 모든 함수가 `async def`?
- [ ] 첫 파라미터가 `db: AsyncSession`?
- [ ] 함수명이 네이밍 컨벤션 따름 (select_/insert_/update_/delete_)?
- [ ] 소프트 삭제 조건 (`del_yn == "N"`) 포함?
- [ ] Service 가 아닌 곳에서 commit 하지 않음?
- [ ] N+1 쿼리 없는가 (relationship 로딩 전략)?
- [ ] 페이징 쿼리에 ORDER BY 있는가?
- [ ] COUNT 와 SELECT 조건 일치하는가?
- [ ] Type hint 완전한가?

## 10. 안티패턴

### 피해야 할 것

**1. Repository 에서 commit**
```python
# 안 좋음
async def insert(db, model):
    db.add(model)
    await db.commit()  # ❌ Repository 가 커밋

# 좋음
async def insert(db, model):
    db.add(model)
    await db.flush()  # ID 생성만
    await db.refresh(model)
    return model
# commit 은 get_db() 에서
```

**2. Service 에서 SQL 직접 작성**
```python
# 안 좋음
async def register(db, params):
    stmt = select(Model).where(...)  # ❌ SQL은 Repository
    result = await db.execute(stmt)

# 좋음: Repository 호출
async def register(db, params):
    existing = await repository.select_by_name(db, params.name)
```

**3. 소프트 삭제 조건 누락**
```python
# 안 좋음
async def select_by_id(db, id):
    stmt = select(Model).where(Model.id == id)  # 삭제된 것도 나옴
    
# 좋음
async def select_by_id(db, id):
    stmt = (
        select(Model)
        .where(Model.id == id)
        .where(Model.del_yn == "N")
    )
```

**4. 페이징 없는 전체 조회**
```python
# 안 좋음: 대용량 위험
async def select_all(db):
    stmt = select(Model)
    result = await db.execute(stmt)
    return result.scalars().all()

# 좋음: 페이징 강제
async def select_list(db, skip=0, limit=100):
    stmt = select(Model).offset(skip).limit(limit)
```

**5. N+1 쿼리**
```python
# 안 좋음
groups = await repo.select_groups(db)
for group in groups:
    members = await repo.select_members_by_group(db, group.id)  # N번 쿼리

# 좋음: selectinload
stmt = select(GroupModel).options(selectinload(GroupModel.members))
```

**6. 동기 코드 섞기**
```python
# 안 좋음
async def select_by_id(db, id):
    result = db.execute(stmt)  # ❌ await 누락
    return result.scalar_one_or_none()

# 좋음
async def select_by_id(db, id):
    result = await db.execute(stmt)
    return result.scalar_one_or_none()
```

**7. 프로덕션 DB로 개발/테스트**
절대 금지. 개발 DB 별도, 테스트는 Testcontainers.

## 11. 테스트용 설정

```python
# tests/conftest.py (pytest)
import pytest_asyncio
from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker


@pytest_asyncio.fixture
async def db_session():
    engine = create_async_engine("postgresql+asyncpg://test:test@localhost/testdb")
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    
    async_session = async_sessionmaker(engine, expire_on_commit=False)
    async with async_session() as session:
        yield session
    
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
    await engine.dispose()
```

---

## 핵심 철학 요약

1. **Repository 레이어 분리** = Java의 `Mapper`
2. **async def + AsyncSession** 일관 사용
3. **함수 네이밍 (select_/insert_/update_/delete_)** = MyBatis 스타일
4. **Service 가 트랜잭션 경계**
5. **소프트 삭제 조건 필수**
6. **페이징 + 동적 쿼리** 지원
7. **N+1 방지** (relationship 로딩 전략)
