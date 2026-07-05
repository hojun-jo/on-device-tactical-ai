# 거부환경 온디바이스 전술 어시스턴트 Flutter + Gemma 구조 설계

## 1. 목적

이 문서는 MVP 기획서를 `Flutter + Gemma/Gemma 4 계열 온디바이스 모델` 기준으로 다시 정리한 문서다. 이 문서는 `제품 구조 설계 기준`이면서 동시에 `Flutter 코드 아키텍처 기준` 역할도 맡는다. 핵심은 아래 항목을 먼저 고정하는 데 있다.

- 오프라인 질의응답 앱을 어떤 화면 구조로 구현할지
- 로컬 검색과 모델 추론 책임을 어디서 나눌지
- MVVM 기준으로 View와 ViewModel 책임을 어떻게 나눌지
- Repository, Service, Use Case 경계를 어디에 둘지
- interface 적용 범위를 어디까지 제한할지
- manual DI와 composition root를 어디에 둘지
- 저사양 단말에서 무엇을 생략할지
- 1주 프로토타입에서 꼭 필요한 최소 시스템만 남길지

이 문서는 기능 범위를 새로 정의하지 않는다. 제품 요구사항은 아래 문서를 따른다.

- [MVP Plan](./on-device-tactical-ai-mvp-plan.md)
- [Feature 01. 오프라인 지식 팩과 로컬 RAG 인덱스](./features/feature-01-offline-knowledge-pack-and-rag-indexing.md)
- [Feature 03. 상황 카드 기반 전술 질의 보조](./features/feature-03-situation-card-and-on-device-reasoning.md)
- [Feature 04. 보안 로그와 저사양 단말 최적화](./features/feature-04-security-audit-and-low-spec-optimization.md)

## 2. 구조 설계 원칙

- 가장 먼저 지켜야 할 것은 `검색과 모델 추론의 분리`다.
- 모델은 답변 문장을 만들고, 검색 범위와 세션 흐름은 앱 코드가 관리한다.
- `Gemma` 계열 모델은 정답 데이터베이스가 아니라 로컬 근거 요약기처럼 써야 한다.
- Flutter는 화면과 상태 전환에 집중하고, 추론은 네이티브 브리지 또는 로컬 런타임에 맡긴다.
- MVP는 완전한 대화형 비서보다 `질문 -> 근거 -> 짧은 답변` 구조가 낫다.
- 네트워크 연결은 전제로 두지 않는다.
- Flutter 코드 아키텍처는 `MVVM + Repository Pattern + selective Use Case`로 고정한다.
- interface는 `Repository + Service` 경계에만 두고, 나머지는 불필요하게 늘리지 않는다.
- DI는 `ChangeNotifier + manual constructor injection + composition root`로 시작한다.
- `Gemma 4`를 쓸 때는 `flutter_gemma + LiteRT-LM` 경로로 고정하고, 검색용 임베딩은 생성 모델과 분리한다.

## 3. Flutter 코드 아키텍처

### 3.1 Flutter 코드 아키텍처 원칙

- `View`는 렌더링, 이벤트 전달, 라우팅만 담당한다.
- `ViewModel`은 화면 상태와 사용자 액션 처리만 담당한다.
- `Repository`는 도메인 기준 API를 제공하고, 외부 저장소나 플러그인 세부사항을 숨긴다.
- `Service`는 플러그인, 스토리지, 로컬 런타임을 감싸는 얇은 래퍼다.
- `UseCase`는 여러 Repository를 엮는 복잡한 플로우에만 사용한다.
- `flutter_gemma`, 임베딩, `qdrant-edge` 접근은 모두 Service 구현 뒤로 숨긴다.

### 3.2 레이어별 책임

코드 레이어는 아래 5개로 고정한다.

| 레이어 | 책임 | 비고 |
| --- | --- | --- |
| `ui/` | View, ViewModel, feature widget | MVVM 화면 단위 |
| `domain/` | domain model, repository interface, service interface, use case | 다른 레이어에 의존하지 않음 |
| `data/` | repository 구현, service 구현, DTO | 플러그인/스토리지 세부 구현 |
| `app/` | 앱 시작점, composition root, 화면 조립 | DI 조립 전용 |
| `core/` | 공통 error, result, logger, clock, 상수 | 레이어 공용 |

import 방향은 아래로 고정한다.

- `ui -> domain`
- `data -> domain`
- `app -> ui/domain/data`
- `domain`은 다른 레이어에 의존하지 않는다.

### 3.3 MVVM 화면 구조

화면과 ViewModel 매핑은 아래로 고정한다.

- `BootScreen` ↔ `BootViewModel`
- `TacticalAssistantScreen` ↔ `TacticalAssistantViewModel`

추가 규칙은 아래를 따른다.

- 패널마다 ViewModel을 쪼개지 않는다.
- `TacticalAssistantScreen` 내부 패널은 하나의 ViewModel 상태를 공유한다.
- ViewModel은 `ChangeNotifier`를 사용한다.
- Widget은 `ListenableBuilder` 기준으로 ViewModel 상태를 구독한다.

`TacticalAssistantViewModel` 상태 모델은 `bool` 플래그 여러 개보다 `phase + 필요한 데이터` 조합을 추천 기본안으로 둔다.

```dart
enum TacticalAssistantPhase {
  booting,
  ready,
  retrieving,
  generating,
  answerReady,
  error,
}

class TacticalAssistantState {
  final TacticalAssistantPhase phase;
  final String queryMode;
  final String queryText;
  final String? cardType;
  final Map<String, String> situationFields;
  final List<RetrievalHit> retrievalHits;
  final TacticalAnswer? answer;
  final List<CitationRef> citations;
  final String? errorMessage;
  final bool hasSearched;
}
```

- `phase`는 `isLoading`, `isGenerating`, `isError` 같은 중복 `bool`을 대신한다.
- `QueryDraft`는 별도 phase를 만들지 않고 `phase = ready`에서 `queryText`, `cardType`, `situationFields` 초안으로 표현한다.
- `AnswerReview`는 별도 phase를 만들지 않고 `phase = answerReady`에서 `answer`, `citations` 값으로 표현한다.
- `retrievalHits`는 검색 결과 0건 처리와 timeout 시 citation 유지 응답에 모두 필요하다.
- `answer`와 `citations`는 답변 화면의 최소 출력 데이터다.
- `errorMessage`는 실패 안내용 최소 필드다.
- `hasSearched`는 첫 진입 상태와 검색 후 빈 결과 상태를 구분할 때 쓴다.
- `activePack`은 현재 MVP가 `번들 코퍼스 1개`이므로 상태 필수값으로 두지 않는다.

### 3.4 Repository와 Service 인터페이스

interface는 `Repository + Service` 경계에만 둔다.

- ViewModel, UseCase, domain model에는 불필요한 interface를 만들지 않는다.
- Repository는 domain model을 반환하고, Service는 플러그인 또는 저장소 세부 구현을 숨긴다.

Repository interface 목록은 아래로 고정한다.

- `KnowledgeCorpusRepository`
- `RetrievalRepository`
- `InferenceRepository`
- `AuditRepository`
- `SettingsRepository`

`KnowledgePackRepository`라는 이름은 쓰지 않고, 문서 전체에서 `KnowledgeCorpusRepository`로 통일한다.

MVP 기준 최소 공개 메서드는 아래로 고정한다.

```dart
abstract interface class KnowledgeCorpusRepository {
  Future<BundledCorpusSummary> getBundledCorpusSummary();
}

abstract interface class InferenceRepository {
  Future<TacticalAnswer> generateAnswer({
    required NormalizedQuery query,
    required List<RetrievalHit> retrievalHits,
  });
}

abstract interface class AuditRepository {
  Future<void> appendEntry(AuditEntry entry);
  Future<List<AuditEntry>> getRecentEntries({int limit = 20});
  Future<AuditSummary> getSummary();
}
```

- `KnowledgeCorpusRepository`는 MVP가 `번들 코퍼스 1개`이므로 메타데이터 조회만 공개한다.
- `InferenceRepository`는 단발 응답 생성만 공개하고, 스트리밍/세션/cancel API는 열지 않는다.
- `AuditRepository`는 기록 추가, 최근 기록 조회, 요약 조회만 공개한다.

Service interface 목록은 아래로 고정한다.

- `BundledCorpusStoreService`
- `LocalRetrievalService`
- `GemmaInferenceService`
- `AuditLogStoreService`
- `PreferencesStoreService`

검색 규칙은 현재 도메인 기준으로 아래처럼 고정한다.

- `키워드 우선 하이브리드`를 사용한다.
- 문서번호, 절 번호, 약어, 장비명 같은 exact term이 많으므로 lexical 점수를 더 높게 둔다.
- 기본 재정렬 가중치는 `keyword 0.6 + embedding 0.4`다.
- keyword 후보 `topK 8`, embedding 후보 `topK 8`을 합친 뒤 중복 chunk를 제거하고 최종 `topK 4`를 모델 컨텍스트로 쓴다.
- exact match 보너스는 `문서번호`, `절 번호`, `약어`, `장비명`에만 주고, 가중 합산 뒤 최종 재정렬 단계에서 chunk당 1회만 더한다.
- MVP는 단말 성능 프로파일을 나누지 않고, 답변 출력 길이 기본값 `256 토큰`을 공통 적용한다.
- 결과가 0건이면 `검색 결과를 찾지 못했다`는 안내를 먼저 붙이고 제한된 응답을 허용한다.

### 3.5 Use Case 적용 기준

Use Case는 선택적으로 사용한다.

반드시 Use Case로 둘 흐름은 아래 3개다.

- 앱 부팅 초기화
- 전술 질의 실행
- 감사 요약 로드

아래 범위는 ViewModel이 Repository를 직접 호출해도 된다.

- 단순 목록 조회
- 단순 설정 저장
- 단순 코퍼스 메타데이터 조회

자료 팩 선택/활성화는 현재 MVP 범위 밖으로 둔다.

- MVP는 `번들 코퍼스 1개`를 전제로 하므로 사용자 선택/활성화 플로우를 만들지 않는다.
- 이후 단순 코퍼스 전환이 생겨도 `ViewModel -> Repository` 직접 호출로 시작한다.
- 코퍼스 전환이 `세션 초기화`, `인덱스 교체`, `캐시 정리`, `audit 기록`까지 함께 묶일 때만 별도 Use Case로 올린다.

### 3.6 의존성 주입과 composition root

DI 방식은 아래로 고정한다.

- 생성자 주입을 기본으로 둔다.
- `main.dart` 또는 `app/`의 composition root에서 객체를 조립한다.
- 전역 service locator는 두지 않는다.
- 상태관리 프레임워크는 추가 도입하지 않는다.
- `ChangeNotifier + manual DI`를 유지한다.

### 3.7 기본 폴더 구조

```text
lib/
├── app/
│   ├── main.dart
│   ├── app_dependencies.dart
│   └── routes/
├── core/
│   ├── error/
│   ├── logging/
│   ├── result/
│   └── utils/
├── domain/
│   ├── models/
│   ├── repositories/
│   ├── services/
│   └── use_cases/
├── data/
│   ├── models/
│   ├── repositories/
│   └── services/
└── ui/
    ├── core/
    └── features/
        ├── boot/
        │   ├── views/
        │   └── view_models/
        └── tactical_assistant/
            ├── views/
            └── view_models/
```

## 4. 앱 구조 개요

앱 전체는 아래 5개 층으로 보면 충분하다.

아래 표는 `코드 레이어`가 아니라 `제품 흐름과 기능 축`을 기준으로 나눈 것이다.

| 층 | 책임 | 포함 요소 |
| --- | --- | --- |
| Flow | 화면 상태 전환 | boot, query, answer |
| Session | 세션과 기록 관리 | corpus ready, recent queries, audit log |
| Knowledge | 번들 문서와 검색 | bundled chunks, manifest, citation lookup |
| Inference | 질의 정규화와 응답 생성 | prompt builder, context packer, local runner |
| Presentation | 화면과 입력 UI | query form, situation card, answer panel |

## 5. 화면과 상태 구조

### 5.1 권장 화면 구성

```text
Boot
└── TacticalAssistantScreen
    ├── QueryInputPanel
    ├── SituationCardPanel
    ├── AnswerPanel
    └── CitationPanel
```

질의 화면과 답변 화면을 따로 분리하지 않아도 된다. 한 화면 안에서 입력 패널과 답변 패널만 유지하는 편이 구현이 빠르다.

### 5.2 런타임 상태 머신

```text
Booting
└── Ready
    ├── QueryDraft
    ├── Retrieving
    ├── Generating
    └── AnswerReview
```

### 5.3 상태 책임

- `Booting`: 앱 초기화와 자료 준비
- `Ready`: 번들 코퍼스 로딩 완료 상태
- `QueryDraft`: `phase = ready` 상태에서 자유 질문 또는 상황 카드 입력 초안을 다루는 구간
- `Retrieving`: 로컬 검색
- `Generating`: 온디바이스 모델 응답 생성
- `AnswerReview`: `phase = answerReady` 상태에서 답변과 근거를 확인하는 구간

## 6. 지식 검색과 응답 생성 데이터 흐름

### 6.1 핵심 원칙

`모델은 자료를 찾지 않고, 검색기가 찾은 자료 위에서만 답한다.`

앱 코드는 아래를 한다.

- 번들 코퍼스 확인
- 문서 chunk 검색
- 인용 후보 정렬
- 실행 기록 저장

모델은 아래를 한다.

- 질문 재구성
- 검색 근거 요약
- 절차형 답변 작성
- 주의사항 정리

### 6.2 권장 흐름

```text
User Query
-> Query Normalizer
-> Local Retrieval
-> Citation Selector
-> Context Packer
-> Gemma Local Runner
-> Answer Formatter
```

### 6.3 예시 JSON 스키마

```json
{
  "corpusId": "bundled_docs_v1",
  "queryMode": "situation_card",
  "query": {
    "intent": "lost_comm_response",
    "terrain": "mountain",
    "time": "night",
    "enemyThreat": "unknown",
    "supplyState": "low"
  },
  "retrieval": {
    "keywordTopK": 8,
    "embeddingTopK": 8,
    "finalTopK": 4
  }
}
```

## 7. 핵심 시스템 구조와 레이어 매핑

### 7.1 UI Layer

- `BootScreen` + `BootViewModel`
- `TacticalAssistantScreen` + `TacticalAssistantViewModel`
- `QueryInputPanel`, `SituationCardPanel`, `AnswerPanel`, `CitationPanel`

`TacticalAssistantScreen` 내부 패널은 모두 하나의 `TacticalAssistantViewModel` 상태를 공유한다.

### 7.2 Domain Layer

- `BundledCorpusSummary`, `QueryDraft`, `SituationCardDraft`, `NormalizedQuery`
- `RetrievalHit`, `CitationRef`, `TacticalAnswer`, `AuditEntry`, `AuditSummary`
- `KnowledgeCorpusRepository`, `RetrievalRepository`, `InferenceRepository`
- `AuditRepository`, `SettingsRepository`
- `BootstrapAppUseCase`, `RunTacticalQueryUseCase`, `LoadAuditSummaryUseCase`

여기서는 UI, 플러그인, 저장소 세부 구현을 모르면 된다.

### 7.3 Data Layer

- `BundledCorpusStoreService`
- `LocalRetrievalService`
- `GemmaInferenceService`
- `AuditLogStoreService`
- `PreferencesStoreService`
- Repository 구현체들

`flutter_gemma`, `flutter_gemma_embeddings`, `flutter_gemma_rag_qdrant`, 로컬 파일 저장소 접근은 모두 이 레이어 안에서만 다룬다.
감사 로그 저장소는 `SQLite` 하나로 시작한다.

### 7.4 App and Core

- `app/`: `main.dart`, composition root, 화면 조립, 기본 라우팅
- `core/`: error, result, logger, utils, 공통 상수

MVP는 기록 저장 범위를 짧게 두는 편이 낫다.
민감 로그 모드에서는 `intent`, `queryMode`, `cardType`, `resultType`, `hasCitation`만 남기고 `summaryText`는 `null`로 저장한다.

## 8. Flutter와 로컬 추론 런타임 역할 분리

### Flutter View와 ViewModel이 맡을 것

- 질의 입력과 상황 카드 UI
- 화면 상태 전환
- 답변 렌더링
- 근거 목록과 문서 열람
- 로컬 로그와 설정 화면
- Use Case와 Repository 호출 트리거

### 로컬 추론 런타임과 Data Layer가 맡을 것

- 모델 로딩
- 토큰 생성
- 임베딩 또는 검색 처리
- 컨텍스트 길이 제어
- 추론 중단과 메모리 회수

모델 실행을 Flutter 다트 코드만으로 해결하려 들지 않는 편이 낫다. View와 ViewModel은 runtime을 직접 다루지 말고 Service와 Repository 뒤로만 접근하면 된다.

### 8.1 Gemma 4 런타임 고정안

2026-07-05 기준으로 `flutter_gemma`는 `Gemma 4 E2B/E4B`를 지원한다. 새 구현은 `FlutterGemma` modern API를 기준으로 잡는 편이 가장 단순하다. MVP는 아래 조합으로 고정한다.

- 코어: `flutter_gemma`
- 생성 엔진: `flutter_gemma_litertlm`
- 임베딩: `flutter_gemma_embeddings`
- 네이티브 RAG 저장소: `flutter_gemma_rag_qdrant`

`Gemma 4`는 `Gemma 3`와 다르게 `.litertlm` 경로와 `ModelType.gemma4`를 써야 한다. `Gemma 3` 계열처럼 `.task`와 `ModelType.gemmaIt`로 묶지 않는 편이 안전하다.

```bash
flutter pub add flutter_gemma
flutter pub add flutter_gemma_litertlm
flutter pub add flutter_gemma_embeddings
flutter pub add flutter_gemma_rag_qdrant
```

```dart
FlutterGemma.initialize(
  inferenceEngines: const [LiteRtLmEngine()],
  embeddingBackends: const [LiteRtEmbeddingBackend()],
  vectorStore: QdrantVectorStore(),
);

await FlutterGemma.installModel(
  modelType: ModelType.gemma4,
).fromAsset('models/gemma4-e2b-it-q8.litertlm').install();
```

`FlutterGemmaPlugin.instance`는 legacy API 예시에 가깝다. MVP의 공개 구현 기준은 `FlutterGemma` modern API로 고정한다.

MVP 기본 모델은 `Gemma 4 E2B`로 고정한다.

- 이유 1: 생성 모델 크기와 저장공간 부담이 가장 낮다.
- 이유 2: 교범 RAG는 모델 크기보다 검색 품질 영향이 더 크다.
- 이유 3: MVP 구현 기준을 하나로 줄이면 테스트와 튜닝 범위가 줄어든다.

RAG에서 중요한 점은 `Gemma 4`를 임베딩 모델로 쓰지 않는 것이다.

- 생성: `Gemma 4 E2B` 또는 `E4B`
- 검색 임베딩: `EmbeddingGemma` 또는 `Gecko`
- 벡터 저장: `qdrant-edge`

이 구분을 지키면 검색 품질과 생성 품질을 독립적으로 조정할 수 있다.

### 8.1.1 EmbeddingGemma 사용 순서

`flutter_gemma`에서 `EmbeddingGemma`는 생성 모델과 별도 경로로 붙인다. 핵심 순서는 아래 3단계면 충분하다.

1. `LiteRtEmbeddingBackend()`를 등록한다.
2. `installEmbedder()`로 `.tflite` 모델과 tokenizer를 설치한다.
3. `getActiveEmbeddingModel()` 또는 RAG API로 임베딩을 사용한다.

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_gemma_embeddings/flutter_gemma_embeddings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await FlutterGemma.initialize(
    embeddingBackends: const [LiteRtEmbeddingBackend()],
  );

  await FlutterGemma.installEmbedder(
    modelType: EmbeddingModelType.embeddingGemma,
  ).fromNetwork(
    embeddingGemmaModelUrl,
    tokenizer: sentencePieceUrl,
  ).install();

  final embedder = await FlutterGemma.getActiveEmbeddingModel();
  final vector = await embedder.generateEmbedding('미 육군 FM 3-0 핵심 요약');

  await embedder.close();
}
```

문서 여러 개를 한 번에 넣을 때는 배치 임베딩을 쓰는 편이 낫다.

```dart
final embedder = await FlutterGemma.getActiveEmbeddingModel();
final vectors = await embedder.generateEmbeddings(
  docs.map((d) => d.content).toList(),
  taskType: TaskType.retrievalDocument,
);
```

RAG 저장소는 `assets/rag/chunks.jsonl`과 `assets/rag/manifest.json`을 읽어 구성하는 편이 단순하다.

```dart
await FlutterGemma.initialize(
  embeddingBackends: const [LiteRtEmbeddingBackend()],
  vectorStore: QdrantVectorStore(),
);
```

여기서 중요한 점은 두 가지다.

- `EmbeddingGemma`는 `.tflite` 모델이다. `Gemma 4` 생성용 `.litertlm`과 다르다.
- 임베딩만 쓸 거면 `flutter_gemma_litertlm`은 없어도 된다.

### 8.2 플랫폼 메모

- Android 태블릿 실기기를 1차 기준으로 둔다.
- iOS 시뮬레이터는 CPU-only 제약이 있어 성능 검증 대상에서 제외하는 편이 낫다.
- Web은 가능해도 큰 모델에는 메모리 한계가 빨리 오므로 MVP 1차 타깃으로 잡지 않는다.

## 9. 데이터 설계

### 9.1 권장 데이터 파일

- `assets/docs/*.pdf`
- `assets/rag/chunks.jsonl`
- `assets/rag/manifest.json`
- `query_templates/situation_cards.json`

### 9.2 저장 데이터

- 최근 질의 요약
- 응답 시간
- 즐겨찾기 질문
- 민감 모드 태그

감사 로그 보관 기간은 `7일`로 고정한다.

전체 대화 영구 저장은 MVP에서 생략해도 된다.

### 9.3 RAG 저장 단위

- 원문 문서는 `문서번호`, `발행일`, `절/문단 번호`, `페이지` 메타데이터를 유지한다.
- 검색 청크 허용 범위는 `400~800 토큰`이고, MVP 기본값은 `600 토큰`으로 고정한다.
- 답변 출력 길이는 단말 프로파일 구분 없이 기본 `256 토큰`으로 고정한다.
- 인용 키는 `FM 3-0 / 2-15 / p.45` 같은 형태로 바로 보여줄 수 있어야 한다.

## 10. 1주 프로토타입 우선순위

### Must Have

- 번들 코퍼스 1개
- 상황 카드 5종
- 로컬 검색
- 근거 포함 답변
- 감사 로그

### Nice to Have

- 즐겨찾기 질문
- 답변 품질 진단 배지
- 장비별 질문 템플릿

### Skip for Now

- 음성 질의
- 이미지 입력
- 다중 사용자 동기화
- 자동 자료 갱신

## 11. 기술 리스크와 대응

- 리스크: 온디바이스 모델 응답이 느릴 수 있다.  
  대응: 컨텍스트 길이를 강하게 제한하고, 출력 길이는 기본 `256 토큰`으로 고정한다.

- 리스크: 검색 없이 생성하면 환각이 생긴다.  
  대응: 하이브리드 검색을 기본으로 두고, 검색 결과가 0건이면 검색 실패 안내를 먼저 붙인 뒤 제한된 응답만 허용한다.

## 12. 외부 기준 문서

- `flutter_gemma` 패키지: <https://pub.dev/packages/flutter_gemma>
- `flutter_gemma_embeddings` 패키지: <https://pub.dev/packages/flutter_gemma_embeddings>
- Gemma 4 개요: <https://ai.google.dev/gemma/docs/core>
- Google AI Edge LLM Inference 가이드: <https://developers.google.com/edge/mediapipe/solutions/genai/llm_inference>
