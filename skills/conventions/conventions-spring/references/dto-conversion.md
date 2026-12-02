> 참고 자료 (v1 스킬 `dto-conversion` 에서 옮김). 상위 대응표가 우선한다. 기존 코드와 다르면 기존 코드를 따른다.
> 원래 설명: Request DTO, Response DTO, VO 간 변환 패턴. toVo()는 Request DTO의 인스턴스 메서드, from()은 Response DTO의 static 팩토리 메서드로 작성. Lombok Builder 패턴 활용. 새 DTO 작성, Controller-Service-Mapper 계층 간 데이터 변환, DTO 리팩토링 시 사용.

# DTO Conversion Pattern

LLAMA의 DTO/VO 변환 패턴. 변환 책임을 명확히 분리하여 각 객체가 자기 변환을 담당.

## 1. 객체 역할

| 객체 | 위치 | 역할 | 변환 책임 |
|------|------|------|-----------|
| Request DTO | `api/{domain}/controller/dto/request/` | Controller 입력 | `toVo()` 인스턴스 메서드 |
| Response DTO | `api/{domain}/controller/dto/response/` | Controller 출력 | `from(vo)` static 메서드 |
| VO | `api/vo/` | Service ↔ Mapper 간 데이터 전달 | (DTO가 양쪽 변환 담당) |

### 데이터 흐름
```
Request DTO  →  VO  →  Mapper (MyBatis)  →  DB
                ↓
              Service
                ↓
              VO  →  Response DTO  →  Client
```

## 2. Request DTO → VO (`toVo()`)

### 패턴
- Request DTO의 **인스턴스 메서드**로 작성
- 필요한 추가 정보(예: `rgtrId`)는 파라미터로 받음
- `@Builder` 로 VO 생성

### 예시

```java
@Getter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@Schema(description = "레이어 등록 요청")
public class LyrCreateRequestDto {

    @NotBlank(message = "레이어명은 필수값입니다.")
    @Size(max = 100, message = "레이어명은 100글자를 넘을 수 없습니다.")
    @Schema(description = "레이어명", example = "산불위험지역")
    private String lyrNm;

    // ... 다른 필드들

    public LyrInfoVo toVo(String rgtrId) {
        return LyrInfoVo.builder()
                .lyrNm(this.lyrNm)
                .lyrDataTyCd(this.lyrDataTyCd)
                // ... 모든 필드 매핑
                .rgtrId(rgtrId)  // 외부에서 받은 값 추가
                .build();
    }
}
```

### 원칙
- **DTO가 자기 데이터를 알고 있으므로 변환 책임을 가짐**
- 인증 정보(userId 등)는 Controller에서 추출해 파라미터로 전달
- 필드 하나씩 명시적으로 매핑 (자동 매핑 지양: 실수 방지)

## 3. VO → Response DTO (`from(vo)`)

### 패턴
- Response DTO의 **static factory 메서드**로 작성
- 이름은 `from(vo)` 또는 `of(vo)` (일관성 유지)
- `@Builder` 로 Response DTO 생성

### 예시

```java
@Getter
@AllArgsConstructor
@Builder
public class LyrCreateResponseDto {

    @Schema(description = "레이어 ID", example = "LR00001")
    private String lyrId;

    @Schema(description = "레이어 명", example = "산사태위험지도")
    private String lyrNm;

    // ... 다른 필드들

    public static LyrCreateResponseDto from(LyrInfoVo vo) {
        return LyrCreateResponseDto.builder()
                .lyrId(vo.getLyrId())
                .lyrNm(vo.getLyrNm())
                // ... 모든 필드 매핑
                .build();
    }
}
```

### 원칙
- **결과물(Response)이 자기 구조를 알고 있으므로 변환 책임을 가짐**
- Service 반환값을 그대로 사용 (VO 구조 신뢰)
- 보안 필드는 Response에 포함하지 않음 (password 등)

## 4. Lombok 어노테이션 조합

### Request DTO
```java
@Getter
@NoArgsConstructor      // Jackson 역직렬화용
@AllArgsConstructor     // Builder 지원용
@Builder                // 테스트 작성 편의
@Schema(description = "...")
```

### Response DTO
```java
@Getter
@AllArgsConstructor     // Builder 지원용
@Builder
// NoArgsConstructor 불필요 (역직렬화 대상 아님)
```

### VO
```java
@Getter
@Setter                 // MyBatis 리플렉션 매핑 대응
@NoArgsConstructor
@AllArgsConstructor
@Builder
```

## 5. 검증 (Validation)

### Request DTO에만 검증 어노테이션

```java
@NotBlank(message = "레이어명은 필수값입니다.")
@Size(max = 100, message = "레이어명은 100글자를 넘을 수 없습니다.")
private String lyrNm;

@Size(max = 2, message = "업무분류코드는 2글자를 넘을 수 없습니다.")
private String jobClsscCd;

@NotEmpty(message = "서비스유형구분코드는 필수값입니다.")
private List<String> svcTyCd;
```

### 자주 쓰는 검증
| 어노테이션 | 용도 |
|------------|------|
| `@NotBlank` | String 필수 (공백만도 불허) |
| `@NotNull` | 객체 null 불허 |
| `@NotEmpty` | Collection/String 비어있음 불허 |
| `@Size(max, min)` | 문자열/컬렉션 크기 |
| `@Pattern(regexp)` | 정규식 |
| `@Email` | 이메일 형식 |
| `@Valid` | 중첩 객체 검증 |

### 메시지 컨벤션
- "XXX는 필수값입니다."
- "XXX는 N글자를 넘을 수 없습니다."
- "XXX 형식이 올바르지 않습니다."

## 6. Swagger @Schema 작성

### 필드별 작성
```java
@Schema(
    description = "레이어데이터코드\n- 01: 레이어그룹\n- 02: 벡터\n- 03: 래스터",
    example = "02",
    allowableValues = {"01", "02", "03"}
)
private String lyrDataTyCd;
```

### 작성 원칙
- **description에 코드 값 의미 모두 명시** (줄바꿈 `\n`)
- **example은 실제 값**
- **allowableValues로 enum 대체** (코드값 제한 명시)

### 클래스 레벨
```java
@Schema(description = "레이어 등록 요청")
public class LyrCreateRequestDto { ... }
```

## 7. Update DTO 특수 처리

### PATCH 방식 (부분 수정)
- null 또는 빈 문자열은 "수정 안 함" 의미
- Service에서 null 체크 후 기존 값 유지

```java
public class LyrUpdateRequestDto {
    // 모든 필드 optional (NotBlank 금지)
    private String lyrNm;
    private String lyrDscrt;
    // ...
    
    public LyrInfoVo toVo(String lyrId, String mdfrId) {
        return LyrInfoVo.builder()
                .lyrId(lyrId)
                .lyrNm(this.lyrNm)
                .lyrDscrt(this.lyrDscrt)
                .mdfrId(mdfrId)
                .build();
    }
}
```

## 8. 체크리스트

DTO/VO 작성/리뷰 시 확인:

- [ ] Request DTO에 `toVo()` 메서드 있는가?
- [ ] Response DTO에 `static from(vo)` 있는가?
- [ ] VO 자체에는 변환 로직 없는가 (DTO가 담당)?
- [ ] Request DTO에 `@Valid` 검증 어노테이션 있는가?
- [ ] Response DTO는 `@NoArgsConstructor` 없는가 (역직렬화 X)?
- [ ] 모든 필드에 `@Schema` 설명 있는가?
- [ ] 코드값 필드에 `allowableValues` 있는가?
- [ ] 민감 정보(password 등)가 Response에 포함되지 않는가?
- [ ] `@Builder` 사용하여 일관성 있는가?

## 9. 안티패턴

### 피해야 할 것

**1. Entity/VO를 Controller에 직접 노출**
```java
// 안 좋음
public ResponseEntity<LyrInfoVo> createLyr(...) {
    return ResponseEntity.ok(lyrService.create(...));  // VO 직접 반환
}
```

**2. Service에서 DTO 사용**
```java
// 안 좋음: Service가 Controller DTO에 의존
@Service
public class LyrService {
    public LyrCreateResponseDto create(LyrCreateRequestDto request) { ... }
}

// 좋음: VO로 전달
public class LyrService {
    public LyrInfoVo create(LyrInfoVo vo) { ... }
}
```

**3. 양방향 변환 한쪽에 몰아넣기**
```java
// 안 좋음: VO가 DTO 변환 담당
public class LyrInfoVo {
    public LyrCreateResponseDto toResponseDto() { ... }  // 역방향 의존
}
```

**4. 리플렉션 기반 자동 매핑 남용**
```java
// 안 좋음: 필드 이름 바뀌면 런타임 오류
BeanUtils.copyProperties(request, vo);
```

**5. Setter로 필드 조립**
```java
// 안 좋음
LyrInfoVo vo = new LyrInfoVo();
vo.setLyrNm(request.getLyrNm());
vo.setLyrDataTyCd(request.getLyrDataTyCd());
// ...

// 좋음: Builder
LyrInfoVo vo = LyrInfoVo.builder()
    .lyrNm(request.getLyrNm())
    .lyrDataTyCd(request.getLyrDataTyCd())
    .build();
```

## 10. 네이밍 컨벤션

### 클래스
- Request: `{Domain}{Action}RequestDto` (예: `LyrCreateRequestDto`, `LyrUpdateRequestDto`)
- Response: `{Domain}{Action}ResponseDto` (예: `LyrCreateResponseDto`, `LyrGetResponseDto`)
- VO: `{Domain}InfoVo` (예: `LyrInfoVo`)

### 메서드
- Request → VO: `toVo(추가파라미터)`
- VO → Response: `from(vo)` static
- 이름 일관성 유지 (프로젝트 전체 동일)

### 필드 (행안부 네이밍)
- DB 컬럼 `lyr_nm` → Java `lyrNm`
- 자동 생성: `rgtrId`, `regDt`, `mdfrId`, `mdfcnDt`
- 삭제: `delYn` ('Y'/'N')
