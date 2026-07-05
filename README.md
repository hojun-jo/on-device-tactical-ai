# On-Device Tactical AI

상황 카드를 먼저 고르고, 번들 문서에서 근거를 찾아, 온디바이스 모델이 답을 정리하는 Flutter 프로토타입이다. 핵심은 `빠른 상황 입력`과 `RAG 기반 근거 제시`다.

## 핵심 기능

- 상황 카드로 빠른 접근
  - `통신 두절 대응`
  - `야간 이동`
  - `매복 접촉 대응`
  - `부상자 후송`
  - `보급 지연`
- 자유 질의와 상황 카드 동시 지원
  - 자유 질의는 직접 질문
  - 상황 카드는 드롭다운 필드로 질의를 표준화
- 로컬 RAG
  - 앱 에셋에 포함된 `manifest.json`, `chunks.jsonl`을 읽어 검색
  - 검색된 청크를 근거로 답변 생성
  - 문서명, PDF 파일명, 페이지 범위를 같이 표시
- 온디바이스 생성
  - `flutter_gemma` 기반 Gemma 모델을 로컬에서 실행
- 감사 로그
  - 최근 질의 수, 평균 응답 시간, 민감 로그 축약 모드 제공

## 동작 흐름

1. 앱 부팅 시 번들 코퍼스와 모델을 준비한다.
2. 사용자가 자유 질의를 입력하거나 상황 카드를 고른다.
3. 상황 카드 선택값을 검색 친화 질의로 변환한다.
4. 로컬 청크에서 관련 근거를 찾는다.
5. Gemma가 `핵심 판단 / 즉시 조치 / 근거 / 주의사항 / 후속 질문` 형식으로 답한다.

## 현재 번들 상태

- 지식 팩: `army_doctrine_core_v1`
- 문서: 2종
- 청크: 104개
- 현재 포함 문서
  - `ARN18138_ADP 1-01 FINAL WEB.pdf`
  - `ARN43323-ADP_3-0-000-WEB-1.pdf`

## 프로젝트 구조

```text
lib/
  app/        앱 부트스트랩과 의존성 구성
  data/       번들 코퍼스 로딩, 로컬 검색, Gemma 연동
  domain/     모델과 유스케이스
  ui/         부팅 화면, 상황 카드, 응답/근거 패널
assets/
  knowledge/  manifest.json, chunks.jsonl, 원본 PDF
  models/     Gemma 런타임 모델 파일
preprocess/
  build_rag_pack.py  PDF -> chunks.jsonl / manifest.json 생성
test/
  app_logic_test.dart
```

## 실행

```bash
flutter pub get
flutter run
```

모델과 번들 코퍼스를 같이 읽기 때문에 첫 실행은 바로 뜨지 않을 수 있다.

## RAG 에셋 다시 만들기

PDF를 바꿨으면 전처리만 다시 돌리면 된다.

```bash
python3 preprocess/build_rag_pack.py --pack-id army_doctrine_core_v1
```

입력 PDF는 `preprocess/input_pdfs/`, 출력은 `preprocess/output/`에 생성된다. 앱이 실제로 읽는 파일은 `assets/knowledge/` 아래다.

