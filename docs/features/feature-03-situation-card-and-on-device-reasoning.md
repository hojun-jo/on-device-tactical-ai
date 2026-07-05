# Feature 03. 상황 카드 기반 전술 질의 보조

## 1. Idea Summary

자유 질문과 함께 짧은 상황 카드 템플릿을 제공해, 현장 사용자가 더 빠르고 일관된 방식으로 질의하고 근거 기반 답을 받게 하는 기능이다.

## 2. Problem This Feature Solves

- 자유 입력만 있으면 질문 품질 차이가 너무 커진다.
- 현장 사용자는 길게 타이핑할 시간이 없다.
- 모델이 질문 의도를 잘못 해석하면 검색 품질도 같이 떨어진다.

## 3. Target User and Usage Context

- 빠른 조치 순서를 알고 싶은 사용자
- 체크리스트 형태 답변을 선호하는 훈련생
- 복합 상황을 짧은 필드 입력으로 정리하려는 실무자

## 4. Feature Concept Definition

### Feature name

상황 카드 기반 전술 질의 보조

### One-sentence definition

질문을 구조화된 상황 카드로 정리해 검색 정확도와 답변 일관성을 높이는 기능이다.

### Why it matters

- 현장 UI는 짧아야 한다.
- 질의 품질이 곧 검색 품질이다.
- 템플릿은 학습용 도구로도 쓸 수 있다.

### Who uses it and when

- 사용자는 메인 질의 화면에서 매번 사용한다.

### MVP relevance

- 우선순위: P0
- MVP는 `자유 질문 + 상황 카드 템플릿`을 함께 제공한다.

### Confirmed requirements

- 최소 5종 상황 카드가 있어야 한다.
- 답변은 고정 섹션 구조를 따라야 한다.
- 자유 질의와 상황 카드를 함께 지원해야 한다.

### Assumptions to keep MVP narrow

- 카드 종류는 고정 목록으로 시작한다.
- 카드 필드는 드롭다운과 짧은 선택값 위주로 만든다.
- 지도 입력이나 센서 연동은 하지 않는다.

## 5. Main User Flow and Interaction Model

### Flow A. 상황 카드 사용

1. 사용자가 상황 카드 종류를 고른다.
2. 지형, 시간, 적 위협, 통신 상태, 보급 상태를 입력한다.
3. 시스템이 이를 표준 질의로 변환한다.
4. 검색과 생성이 실행된다.

### Flow B. 답변 확인

1. 시스템이 핵심 판단을 요약한다.
2. 즉시 조치와 주의사항을 단계형으로 보여준다.
3. 후속 질문 추천을 제시한다.

## 6. Inputs, Outputs, and States

### Inputs

- 카드 종류 선택
- 상황 필드 입력
- 자유 질문 입력

### Outputs

- 구조화된 질의
- 절차형 답변
- 후속 질문 추천

### Progress state fields

- `queryMode`
- `situationCardType`
- `situationFields`
- `normalizedQuery`

## 7. Business Rules

- 상황 카드는 검색 친화적 질의로 변환되어야 한다.
- 답변은 `핵심 판단`, `즉시 조치`, `근거`, `주의사항` 순서를 유지한다.
- 검색 근거가 약하면 후속 질문을 더 우선적으로 제안한다.

## 8. Validation and Error Handling

- 필수 필드가 비면 카드 실행을 막는다.
- 카드 값이 모순되면 수정 안내를 준다.
- 생성 실패 시 검색 결과 요약만 먼저 보여준다.

## 9. Edge Cases and Resolved Decisions

### Edge cases

- 사용자가 자유 질문과 카드 값을 서로 다르게 입력하는 경우
- 같은 상황에 너무 많은 후속 질문이 생성되는 경우

### Resolved decisions

- MVP는 카드 값을 우선하고 자유 문장은 보조 문맥으로만 사용한다.
- 후속 질문은 최대 3개까지만 보여준다.

## 10. Product Implications and Dependencies

- [Feature 01. 오프라인 지식 팩과 로컬 RAG 인덱스](./feature-01-offline-knowledge-pack-and-rag-indexing.md)가 검색 결과를 제공한다.

## 11. Recommendation and Next Decision

### Recommendation

MVP는 자유 대화형 UX보다 상황 카드 템플릿을 먼저 다듬는 편이 맞다.

### Next decisions

1. 카드 종류를 임무형 기준으로 나눌지 장비형 기준으로 나눌지 정해야 한다.
2. 후속 질문 추천을 규칙 기반으로 둘지 모델 생성으로 둘지 정해야 한다.

## 12. MVP Acceptance Criteria

- 5종 이상의 상황 카드를 제공한다.
- 카드 입력만으로 답변 생성이 가능하다.
- 답변이 고정 섹션 구조를 따른다.

## 13. Out of Scope

- 음성 입력 카드
- 지도 기반 위치 선택
- 장문 대화 메모리
