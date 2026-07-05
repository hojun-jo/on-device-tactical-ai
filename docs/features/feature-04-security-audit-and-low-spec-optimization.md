# Feature 04. 보안 로그와 저사양 단말 최적화

## 1. Idea Summary

로컬 질의 기록, 응답 시간, 캐시 상태를 관리하고, 저사양 단말에서도 최소한의 응답 속도를 유지하도록 시스템을 조정하는 기능이다.

## 2. Problem This Feature Solves

- 느린 오프라인 모델은 현장에서 바로 외면받는다.
- 감사 로그가 없으면 사후 통제가 어렵다.
- 무한히 긴 컨텍스트와 기록 저장은 단말 자원을 금방 잡아먹는다.

## 3. Target User and Usage Context

- 응답 속도를 점검해야 하는 운영자
- 장비 상태와 최근 질의를 확인하는 관리자
- 저사양 단말에서 반복 질의하는 현장 사용자

## 4. Feature Concept Definition

### Feature name

보안 로그와 저사양 단말 최적화

### One-sentence definition

오프라인 어시스턴트의 사용 흔적과 성능 상태를 기록하고, 단말 제약에 맞게 추론 비용을 통제하는 기능이다.

### Why it matters

- 속도와 기록은 실제 배치 가능성을 좌우한다.
- 보안 도구는 누가 무엇을 했는지 남겨야 한다.
- 온디바이스 모델은 자원 한도를 넘기기 쉽다.

### Who uses it and when

- 사용자는 질의할 때 간접적으로 영향을 받는다.
- 운영자는 필요 시 로컬 저장소 기준으로 기록을 점검한다.

### MVP relevance

- 우선순위: P1
- 없으면 데모는 가능하지만 운영 관점 가치가 낮다.

### Confirmed requirements

- 최근 질의 기록과 응답 시간 통계가 로컬 저장소에 남아야 한다.
- 민감 질의는 요약 로그 모드를 지원해야 한다.
- 오프라인 상태에서도 로그 저장과 캐시 정리가 동작해야 한다.

### Assumptions to keep MVP narrow

- 로그는 로컬 `SQLite` 저장소에 저장한다.
- 성능 최적화는 모델 선택, 컨텍스트 길이, 출력 길이 제한 위주로 시작한다.
- 상세 하드웨어 계측은 하지 않는다.

## 5. Main User Flow and Interaction Model

### Flow A. 질의 실행 기록

1. 사용자가 질문을 실행한다.
2. 시스템이 응답 시간과 실행 결과를 저장한다.
3. 민감 설정에 따라 `summaryText`를 비우고 분류 태그만 기록한다.

## 6. Inputs, Outputs, and States

### Inputs

- 질의 실행
- 캐시 정리
- 로그 정책 변경

### Outputs

- 응답 시간 통계
- 최근 질의 로그
- 저장소 상태
- 캐시 사용량

### Progress state fields

- `responseLatencyMs`
- `auditMode`
- `recentQueryCount`
- `cacheUsageBytes`

## 7. Business Rules

- 로그는 기본적으로 로컬에만 저장한다.
- 민감 모드에서는 질의 원문 대신 고정 enum 태그만 남긴다.
- 민감 모드 태그는 `intent`, `queryMode`, `cardType`, `resultType`, `hasCitation`으로 고정한다.
- 민감 모드에서는 `summaryText = null`로 저장한다.
- 태그 값은 자유 텍스트가 아니라 미리 정의한 enum만 쓴다.
- 컨텍스트 길이는 강하게 제한하고, 출력 길이는 단말 프로파일 구분 없이 전역 기본값 `256 토큰`으로 고정한다.

## 8. Validation and Error Handling

- 로그 저장 실패 시 메모리 임시 버퍼에 보관한다.
- 캐시 정리 실패 시 재시도 안내를 보여준다.
- 모델 메모리 부족 시 더 짧은 응답 모드로 자동 전환한다.

## 9. Edge Cases and Resolved Decisions

### Edge cases

- 장시간 사용으로 로그와 캐시가 과도하게 쌓이는 경우
- 저사양 장비에서 특정 질문만 과도하게 느린 경우

### Resolved decisions

- MVP는 로그 보관 기간을 `7일`로 고정하고 자동 순환 삭제한다.
- MVP는 기기 성능별 단말 프로파일을 두지 않고, 답변 출력 길이는 기본 `256 토큰`으로 고정한다.
- 추론 시간 초과 시 장문 답변을 중단하고, 검색 결과가 있으면 citation을 유지한 짧은 답변만 남긴다. 검색 결과가 0건이면 검색 실패 안내를 먼저 붙인다.
- 감사 로그 저장소는 단일 `SQLite` 테이블로 시작한다.
- 기본 로그 컬럼은 `createdAt`, `intent`, `queryMode`, `cardType`, `resultType`, `latencyMs`, `tokenCount`, `hasCitation`, `summaryText`로 둔다.
- MVP는 사용자용 감사 화면을 두지 않고, 감사 로그는 로컬 저장소 기준으로만 점검한다.

## 10. Product Implications and Dependencies

- [Feature 03. 상황 카드 기반 전술 질의 보조](./feature-03-situation-card-and-on-device-reasoning.md)가 질의 구조를 표준화해 캐시 효율에 도움을 준다.

## 11. Recommendation and Next Decision

### Recommendation

MVP에서는 모델 교체보다 먼저 컨텍스트 길이와 출력 형식을 줄이는 최적화가 더 싸다.

### Next decisions

1. 메모리 부족 자동 축소 모드에서 출력 길이를 `256 토큰`보다 얼마나 더 낮출지 실측 기준을 정해야 한다.

## 12. MVP Acceptance Criteria

- 응답 시간과 최근 질의 통계가 로컬 저장소에 기록된다.
- 민감 질의 로그 축약 모드를 켤 수 있다.
- 오프라인 상태에서도 로그 저장과 캐시 정리가 동작한다.

## 13. Out of Scope

- 원격 로그 수집
- 상세 GPU 프로파일링
- 자동 모델 다운로드
