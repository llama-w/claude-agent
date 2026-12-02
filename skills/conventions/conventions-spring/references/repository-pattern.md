> 참고 자료 (v1 스킬 `repository-pattern` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: MyBatis Mapper 인터페이스와 XML 기반 데이터 접근 계층 작성. Service에서 VO로 데이터를 주고받고, Mapper가 SQL 실행 담당. 새 Mapper 작성, 복잡 쿼리 구현, 페이징 처리, 동적 쿼리 작성, MyBatis → JPA 변환 또는 반대 상황에 사용.

# Repository Pattern (MyBatis 중심)

LLAMA의 데이터 접근 계층 작성 원칙. 주로 MyBatis 사용하되, JPA 사용 시 대응 방법도 포함.

## 1. 기본 구조

### 패키지 구조 (MyBatis)
```
api/{domain}/
├── mapper/
│   ├── {Domain}Mapper.java          # 인터페이스
│   └── {Domain}Mapper.xml           # SQL (resources/mapper/ 하위)
└── service/
    └── {Domain}Service.java
api/vo/
└── {Domain}InfoVo.java              # Mapper ↔ Service 간 전달 객체
```

### 데이터 흐름
```
Service  →  Mapper 인터페이스  →  XML SQL  →  DB
           (VO 전달)          (VO 매핑)
```

## 2. Mapper 인터페이스

### 작성 원칙
- **`@Mapper` 어노테이션** (Spring Boot 자동 등록) 또는 Config에서 스캔
- **메서드명 = SQL id** (XML의 `<select id="...">` 와 일치)
- **파라미터는 VO 또는 단순 타입**
- **반환 타입은 VO 또는 List<VO>**

### 예시

```java
package {pkg}.api.lyr.mapper;

import {pkg}.api.vo.LyrInfoVo;
import org.apache.ibatis.annotations.Mapper;

import java.util.List;

@Mapper
public interface LyrMapper {
    
    void insertLyr(LyrInfoVo vo);
    
    LyrInfoVo selectLyrById(String lyrId);
    
    List<LyrInfoVo> selectLyrList(LyrInfoVo searchVo);
    
    int countLyr(LyrInfoVo searchVo);
    
    void updateLyr(LyrInfoVo vo);
    
    void deleteLyr(LyrInfoVo vo);
}
```

### 메서드 네이밍 컨벤션
| prefix | 용도 | 예시 |
|--------|------|------|
| `select` | 조회 | `selectLyrById`, `selectLyrList` |
| `insert` | 삽입 | `insertLyr` |
| `update` | 수정 | `updateLyr` |
| `delete` | 삭제 (물리/논리 모두) | `deleteLyr` |
| `count` | 집계 | `countLyr` |
| `exists` | 존재 확인 | `existsByLyrNm` |

## 3. Mapper XML

### 파일 위치
```
src/main/resources/mapper/{domain}/LyrMapper.xml
```

### 기본 구조

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE mapper PUBLIC "-//mybatis.org//DTD Mapper 3.0//EN"
        "http://mybatis.org/dtd/mybatis-3-mapper.dtd">

<mapper namespace="{pkg}.api.lyr.mapper.LyrMapper">

    <!-- ResultMap 정의 -->
    <resultMap id="LyrInfoVoMap" type="{pkg}.api.vo.LyrInfoVo">
        <id property="lyrId" column="lyr_id"/>
        <result property="lyrNm" column="lyr_nm"/>
        <result property="lyrDataTyCd" column="lyr_data_ty_cd"/>
        <result property="regDt" column="reg_dt"/>
        <result property="rgtrId" column="rgtr_id"/>
        <!-- ... -->
    </resultMap>

    <!-- INSERT -->
    <insert id="insertLyr" parameterType="{pkg}.api.vo.LyrInfoVo">
        INSERT INTO lyr_info (
            lyr_id,
            lyr_nm,
            lyr_data_ty_cd,
            reg_dt,
            rgtr_id,
            del_yn
        ) VALUES (
            #{lyrId},
            #{lyrNm},
            #{lyrDataTyCd},
            CURRENT_TIMESTAMP,
            #{rgtrId},
            'N'
        )
    </insert>

    <!-- SELECT by ID -->
    <select id="selectLyrById" resultMap="LyrInfoVoMap">
        SELECT *
          FROM lyr_info
         WHERE lyr_id = #{lyrId}
           AND del_yn = 'N'
    </select>

    <!-- SELECT List with pagination -->
    <select id="selectLyrList" resultMap="LyrInfoVoMap">
        SELECT *
          FROM lyr_info
         WHERE del_yn = 'N'
        <if test="lyrNm != null and lyrNm != ''">
           AND lyr_nm LIKE CONCAT('%', #{lyrNm}, '%')
        </if>
        <if test="lyrDataTyCd != null and lyrDataTyCd != ''">
           AND lyr_data_ty_cd = #{lyrDataTyCd}
        </if>
         ORDER BY reg_dt DESC
         LIMIT #{pageSize} OFFSET #{offset}
    </select>

    <!-- COUNT -->
    <select id="countLyr" resultType="int">
        SELECT COUNT(*)
          FROM lyr_info
         WHERE del_yn = 'N'
        <if test="lyrNm != null and lyrNm != ''">
           AND lyr_nm LIKE CONCAT('%', #{lyrNm}, '%')
        </if>
    </select>

    <!-- PATCH UPDATE (동적) -->
    <update id="updateLyr" parameterType="{pkg}.api.vo.LyrInfoVo">
        UPDATE lyr_info
        <set>
            <if test="lyrNm != null and lyrNm != ''">
                lyr_nm = #{lyrNm},
            </if>
            <if test="lyrDataTyCd != null and lyrDataTyCd != ''">
                lyr_data_ty_cd = #{lyrDataTyCd},
            </if>
            <if test="lyrDscrt != null and lyrDscrt != ''">
                lyr_dscrt = #{lyrDscrt},
            </if>
            mdfcn_dt = CURRENT_TIMESTAMP,
            mdfr_id = #{mdfrId}
        </set>
         WHERE lyr_id = #{lyrId}
           AND del_yn = 'N'
    </update>

    <!-- 논리 삭제 -->
    <update id="deleteLyr" parameterType="{pkg}.api.vo.LyrInfoVo">
        UPDATE lyr_info
           SET del_yn = 'Y',
               use_stts_se_cd = '99',
               mdfcn_dt = CURRENT_TIMESTAMP,
               mdfr_id = #{mdfrId}
         WHERE lyr_id = #{lyrId}
           AND del_yn = 'N'
    </update>

</mapper>
```

## 4. XML 작성 원칙

### SQL 포맷팅
- 키워드 대문자 (`SELECT`, `FROM`, `WHERE`)
- 정렬 맞추기 (가독성):
  ```
  SELECT ...
    FROM ...
   WHERE ...
  ```
- 들여쓰기 4 space
- `,` 는 라인 뒤에

### #{} vs ${}
| 표기 | 용도 | SQL Injection |
|------|------|---------------|
| `#{param}` | **일반 파라미터 (99% 이걸 사용)** | 안전 (PreparedStatement) |
| `${param}` | 테이블명, 컬럼명 등 동적 | **위험 (반드시 화이트리스트 검증)** |

### 동적 쿼리
- **`<if>`**: 단일 조건
- **`<choose>` / `<when>` / `<otherwise>`**: if-elseif-else
- **`<where>`**: 앞의 `AND`/`OR` 자동 제거
- **`<set>`**: UPDATE의 `,` 자동 처리
- **`<foreach>`**: IN 절, 대량 INSERT

#### `<foreach>` 예시 (IN 절)
```xml
<select id="selectLyrByIds" resultMap="LyrInfoVoMap">
    SELECT * FROM lyr_info
     WHERE lyr_id IN
    <foreach collection="lyrIds" item="id" open="(" close=")" separator=",">
        #{id}
    </foreach>
</select>
```

### ResultMap
- **컬럼명 스네이크케이스 ↔ Java camelCase 매핑 필수**
- 복잡한 관계 매핑(`<association>`, `<collection>`) 지원
- 간단한 경우 `resultType="..."` 로 대체 가능 (auto-mapping)

#### 설정으로 자동 매핑 (application.yml)
```yaml
mybatis:
  configuration:
    map-underscore-to-camel-case: true
```
→ 이 설정 있으면 단순 조회는 `resultType` 만으로도 OK.

## 5. 페이징 처리

### VO에 페이징 필드 포함
```java
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class LyrInfoVo {
    // 도메인 필드...
    private String lyrId;
    private String lyrNm;
    
    // 페이징 필드
    private int pageNum;
    private int pageSize;
    
    // 계산 필드
    public int getOffset() {
        return (pageNum - 1) * pageSize;
    }
}
```

### Service에서 페이징 조합
```java
public PageResponseDto<LyrInfoVo> getList(LyrInfoVo searchVo) {
    int totalCount = lyrMapper.countLyr(searchVo);
    List<LyrInfoVo> items = lyrMapper.selectLyrList(searchVo);
    return PageResponseDto.of(totalCount, searchVo.getPageSize(), items);
}
```

## 6. ID 자동 생성

### Service에서 ID 생성
```java
public LyrInfoVo create(LyrInfoVo vo) {
    String newId = generateLyrId();  // 'LR' + 6자리
    vo.setLyrId(newId);
    lyrMapper.insertLyr(vo);
    return vo;
}

private String generateLyrId() {
    int seq = lyrMapper.getNextLyrSequence();
    return String.format("LR%06d", seq);
}
```

### 또는 XML에서 KeyGenerator
```xml
<insert id="insertLyr" parameterType="...LyrInfoVo">
    <selectKey keyProperty="lyrId" resultType="String" order="BEFORE">
        SELECT 'LR' || LPAD(lyr_seq.nextval, 6, '0') FROM dual
    </selectKey>
    INSERT INTO lyr_info ( ... )
</insert>
```

## 7. 트랜잭션

### Service 레이어에 설정
```java
@Service
@RequiredArgsConstructor
public class LyrService {
    private final LyrMapper lyrMapper;
    
    @Transactional
    public LyrInfoVo create(LyrInfoVo vo) {
        // 여러 Mapper 호출이 하나의 트랜잭션
        lyrMapper.insertLyr(vo);
        // ...
        return vo;
    }
    
    @Transactional(readOnly = true)
    public LyrInfoVo findById(String lyrId) {
        LyrInfoVo vo = lyrMapper.selectLyrById(lyrId);
        if (vo == null) {
            throw new LyrNotFoundException(lyrId);
        }
        return vo;
    }
}
```

### 원칙
- **쓰기 작업**: `@Transactional`
- **읽기 전용**: `@Transactional(readOnly = true)` (성능)
- **Mapper 자체에는 @Transactional 안 붙임**

## 8. 체크리스트

MyBatis Mapper 작성/리뷰 시 확인:

- [ ] Mapper 인터페이스에 `@Mapper` 붙었는가?
- [ ] 메서드명과 XML id가 일치하는가?
- [ ] VO로 파라미터/반환 타입 통일됐는가?
- [ ] `#{}` 사용 (SQL Injection 방지)?
- [ ] `${}` 사용 시 화이트리스트 검증했는가?
- [ ] 동적 쿼리에 `<where>`, `<set>` 사용했는가?
- [ ] 소프트 삭제 조건 `del_yn = 'N'` 포함됐는가?
- [ ] 페이징 쿼리에 `ORDER BY` 있는가?
- [ ] `COUNT` 쿼리와 `SELECT` 쿼리 조건 일치하는가?
- [ ] ResultMap이 필요한 경우 정의됐는가?
- [ ] 업데이트 시 `mdfcn_dt`, `mdfr_id` 자동 갱신 되는가?

## 9. 안티패턴

### 피해야 할 것

**1. `${}` 로 사용자 입력 직접 사용**
```xml
<!-- 안 좋음: SQL Injection -->
WHERE lyr_nm = '${lyrNm}'

<!-- 좋음 -->
WHERE lyr_nm = #{lyrNm}
```

**2. Service 로직이 XML에**
```xml
<!-- 안 좋음: 복잡한 비즈니스 로직을 SQL에 -->
<select>
    SELECT ... CASE WHEN ... THEN complex_logic ...
</select>

<!-- 좋음: Java 코드로 -->
```

**3. N+1 쿼리**
```java
// 안 좋음
List<LyrInfoVo> lyrList = lyrMapper.selectAll();
for (LyrInfoVo lyr : lyrList) {
    List<FileInfoVo> files = fileMapper.selectByLyrId(lyr.getLyrId());  // N번 쿼리
}

// 좋음: JOIN 또는 IN 절
```

**4. Mapper에서 Exception 변환**
```java
// 안 좋음: Mapper는 기술 레이어
public LyrInfoVo selectLyrById(String id) {
    LyrInfoVo vo = ...;
    if (vo == null) throw new BusinessException(...);  // Service 책임
    return vo;
}
```

**5. 페이징 없이 전체 조회**
```xml
<!-- 안 좋음: 대용량 테이블 -->
<select id="selectAll">
    SELECT * FROM lyr_info
</select>
```

**6. SELECT * 남발**
```xml
<!-- 주의: 컬럼 추가 시 의도치 않은 영향 -->
SELECT * FROM lyr_info

<!-- 권장: 명시적 -->
SELECT lyr_id, lyr_nm, ... FROM lyr_info
```
※ 단, ResultMap 쓰면 `SELECT *` 도 OK.

## 10. JPA 대안 (참고)

프로젝트가 JPA 사용 시 대응 패턴.

### Repository 인터페이스
```java
public interface LyrRepository extends JpaRepository<Lyr, String> {
    Optional<Lyr> findByLyrIdAndDelYn(String lyrId, String delYn);
    
    @Query("SELECT l FROM Lyr l WHERE l.delYn = 'N' AND l.lyrNm LIKE %:name%")
    Page<Lyr> searchByName(@Param("name") String name, Pageable pageable);
}
```

### Entity
```java
@Entity
@Table(name = "lyr_info")
@Getter
@NoArgsConstructor
public class Lyr {
    @Id
    @Column(name = "lyr_id")
    private String lyrId;
    
    @Column(name = "lyr_nm")
    private String lyrNm;
    
    // ...
}
```

### 변환
- JPA Entity ↔ VO (또는 바로 DTO) 변환 계층 유지
- 네이티브 쿼리 필요 시 `@Query(nativeQuery = true)`

### MyBatis vs JPA 선택
| 상황 | 추천 |
|------|------|
| 복잡한 SQL 많음 | MyBatis |
| 레거시 DB 스키마 | MyBatis |
| 단순 CRUD 위주 | JPA |
| DDD 도메인 모델 강조 | JPA |
| 행안부 스타일 네이밍 | MyBatis (수동 매핑 편함) |

## 11. MyBatis 설정 팁

### application.yml
```yaml
mybatis:
  mapper-locations: classpath:mapper/**/*.xml
  type-aliases-package: {pkg}.api.vo
  configuration:
    map-underscore-to-camel-case: true
    default-statement-timeout: 30
    log-impl: org.apache.ibatis.logging.stdout.StdOutImpl  # 개발 시 SQL 출력
```

### 로깅
```yaml
logging:
  level:
    {pkg}.api.lyr.mapper: DEBUG
```
→ 해당 패키지 Mapper SQL 만 로그 출력
