# AGENT.md

## 목적

이 저장소의 구현은 `docs/`를 기준으로 한다. 특히 아래 문서를 우선 참조한다.

- `docs/on-device-tactical-ai-mvp-plan.md`
- `docs/on-device-tactical-ai-flutter-gemma-structure-design.md`
- `docs/features/feature-01-offline-knowledge-pack-and-rag-indexing.md`
- `docs/features/feature-03-situation-card-and-on-device-reasoning.md`
- `docs/features/feature-04-security-audit-and-low-spec-optimization.md`

## 작업 원칙

- 코드는 항상 `docs/` 내용에 맞춰 작성한다.
- 문서와 상충되는 구현 지시를 받으면 임의로 해석하지 말고 먼저 질문한다.
- 문서에 없는 요구사항은 바로 확장하지 말고 MVP 범위인지 먼저 확인한다.
- Flutter 구현은 `docs/on-device-tactical-ai-flutter-gemma-structure-design.md`의 `MVVM + Repository + interface` 구조를 따른다.
- 제품 흐름은 `번들 코퍼스 확인 -> 질의 입력 -> 로컬 검색 -> 근거 기반 답변 -> 기록`을 기준으로 유지한다.
- 답변 생성보다 `로컬 검색`, `근거 표시`, `오프라인 동작`을 먼저 만족시킨다.

## 스킬 사용

- Flutter 작업은 관련 `flutter-*` 스킬을 우선 사용한다.
- Dart 작업은 관련 `dart-*` 스킬을 우선 사용한다.
- 기본 작업 방식은 `ponytail` 스킬 원칙을 따른다.

## Ponytail 기준

- 가장 작은 변경으로 끝낸다.
- 새 추상화, 새 의존성, 새 설정은 필요할 때만 추가한다.
- 기존 코드나 표준 라이브러리로 해결 가능하면 재사용한다.
- 버그는 증상 위치가 아니라 공통 경로의 원인에서 고친다.

## 구현 메모

- `Flutter`는 UI와 상태 전환에 집중한다.
- 검색과 모델 추론 책임은 분리한다.
- 온디바이스 MVP에서는 장문 대화보다 짧은 근거 기반 응답을 우선한다.
