# Feature 01. 오프라인 지식 팩과 로컬 RAG 인덱스

## 1. Idea Summary

교범, SOP, 장비 매뉴얼을 단말 내부 번들 코퍼스로 묶고, 오프라인 검색 가능한 인덱스로 바꿔 답변의 근거를 만드는 기능이다.

## 2. Problem This Feature Solves

- 외부망이 없으면 클라우드 검색에 의존할 수 없다.
- 모델 단독 답변은 교범 근거가 약해질 수 있다.
- 문서가 많아질수록 사용자가 직접 찾는 방식은 느리다.

## 3. Target User and Usage Context

- 현장에서 빠르게 절차 문서를 찾아야 하는 사용자
- 여러 교범을 한 장비에서 참조하는 훈련생
- 보안상 외부 검색이 불가능한 단말 사용자

## 4. Feature Concept Definition

### Feature name

오프라인 지식 팩과 로컬 RAG 인덱스

### One-sentence definition

단말 내부 문서를 검색 가능한 근거 조각으로 구조화해 온디바이스 답변의 기반으로 쓰는 기능이다.

### Why it matters

- 오프라인 동작의 토대다.
- 답변의 신뢰도는 검색 품질에 달려 있다.
- 문서명과 절 번호를 붙여야 교육용 도구로 쓸 수 있다.

### Who uses it and when

- 사용자는 질의할 때 간접적으로 사용한다.
- 관리자는 자료 팩을 준비할 때 직접 사용한다.

### MVP relevance

- 우선순위: P0
- 이 기능이 없으면 온디바이스 전술 어시스턴트가 아니라 일반 챗봇이 된다.

### Confirmed requirements

- 최소 3종 문서를 단일 번들 코퍼스로 포함할 수 있어야 한다.
- 모든 답변 전 검색 단계가 있어야 한다.
- 인용 메타데이터를 보여줘야 한다.
- 생성 모델과 검색 임베딩 모델은 분리할 수 있어야 한다.
- RAG 산출물은 앱 런타임이 아니라 에셋 준비 단계에서 이미 생성되어 있어야 한다.

### Assumptions to keep MVP narrow

- 문서와 RAG 산출물은 앱 외부에서 미리 정리된 상태로 에셋에 포함된다.
- 실시간 문서 수정은 지원하지 않는다.
- 문서 포맷은 제한된 몇 가지로 시작한다.

## 5. Main User Flow and Interaction Model

### Flow A. 자료 팩 준비

1. 관리자가 문서 원본과 `chunks.jsonl`, `manifest.json` 같은 RAG 산출물을 앱 에셋으로 준비한다.
2. 앱은 부팅 시 번들 코퍼스와 RAG 산출물 존재 여부만 확인한다.

### Flow B. 자료 검색

1. 사용자가 질문한다.
2. 시스템이 관련 문서 조각을 찾는다.
3. 상위 근거가 응답 생성으로 전달된다.

## 6. Inputs, Outputs, and States

### Inputs

- 번들 문서 코퍼스
- 사용자 질의

### Outputs

- 검색 결과 목록
- 인용 가능한 문서 조각
- 문서명과 절 번호

### Progress state fields

- `documentChunkIds[]`
- `retrievalTopK`
- `citationRefs[]`

## 7. Business Rules

- 검색 결과는 현재 번들 코퍼스 범위 안에서만 나온다.
- 검색은 `키워드 우선 하이브리드`로 간다.
- 군 교범 도메인 특성상 문서번호, 약어, 장비명, 절 번호 같은 exact term 매치를 임베딩 유사도보다 먼저 본다.
- 문서 조각은 절차 단위 우선으로 자르되, MVP 기본 청크 크기는 `600 토큰`으로 고정한다.
- 검색 결과가 0건이면 `검색 결과를 찾지 못했다`는 안내를 먼저 붙이고 제한된 응답을 허용한다.
- 문서 조각에는 최소 `문서번호`, `문단 번호`, `페이지`가 붙어야 한다.

## 8. Validation and Error Handling

- 번들 manifest가 없으면 검색 기능을 열지 않는다.
- 중복 버전 문서는 최신 승인본만 활성화한다.
- 검색 결과가 0건이면 빈 답변 대신 검색 실패 안내와 재질문 가이드를 보여준다.

## 9. Edge Cases and Resolved Decisions

### Edge cases

- 같은 주제를 여러 문서가 다르게 설명하는 경우
- 스캔 문서 품질이 낮아 텍스트 추출이 깨지는 경우

### Resolved decisions

- MVP는 충돌 문서를 모두 보여주고 자동 조정은 하지 않는다.
- 품질 낮은 원본은 에셋 준비 단계에서 제외한다.
- MVP는 `번들 코퍼스 1개`만 사용하고, 사용자 자료 팩 선택/활성화 화면은 두지 않는다.
- 2026-07-05 기준 Flutter MVP는 `Gemma 4` 생성과 별도 임베딩 백엔드를 함께 쓴다.
- `flutter_gemma`에서는 `installEmbedder()`로 임베딩 모델을 별도 설치한다.
- 하이브리드 검색은 `keyword 0.6 + embedding 0.4` 가중 재정렬을 기본으로 둔다.
- 키워드 검색과 임베딩 검색은 각각 `topK 8`까지 뽑고, 중복 chunk를 제거한 뒤 최종 `topK 4`를 컨텍스트로 쓴다.
- exact match 보너스는 `문서번호`, `절 번호`, `약어`, `장비명`에만 주고, `keyword 0.6 + embedding 0.4` 합산 뒤 최종 재정렬 단계에서 chunk당 1회만 더한다.
- 청크 크기 `400~800 토큰`은 허용 범위이고, MVP 구현 기본값은 `600 토큰`이다.

## 10. Product Implications and Dependencies

- [Feature 03. 상황 카드 기반 전술 질의 보조](./feature-03-situation-card-and-on-device-reasoning.md)가 검색 친화 질의를 만든다.

## 11. Recommendation and Next Decision

### Recommendation

MVP는 문서 수를 늘리기보다 자료 품질과 chunk 규칙을 먼저 안정화하는 편이 낫다.

### Next decisions

1. manifest 버전 관리 규칙을 얼마나 엄격히 둘지 정해야 한다.

## 12. MVP Acceptance Criteria

- 번들 코퍼스를 로컬에서 읽을 수 있다.
- 질문 시 근거 문서 조각을 반환할 수 있다.
- 인용 메타데이터를 답변과 함께 볼 수 있다.

## 13. Out of Scope

- 실시간 문서 편집
- 외부 서버 문서 동기화
- 자동 OCR 개선 파이프라인
