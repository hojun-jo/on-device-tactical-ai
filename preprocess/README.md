# RAG Preprocess

이 폴더 안에서만 PDF 전처리를 한다.

## 폴더 구조

```text
preprocess/
├── README.md
├── build_rag_pack.py
├── input_pdfs/
│   └── .gitkeep
└── output/
    └── .gitkeep
```

## 하는 일

- `input_pdfs/*.pdf`를 읽는다.
- 페이지 텍스트를 추출한다.
- 반복되는 머리말/꼬리말을 약하게 제거한다.
- 문단 비슷한 단위로 나눈 뒤 청크로 묶는다.
- `output/chunks.jsonl`과 `output/manifest.json`을 만든다.

첫 버전은 임베딩을 만들지 않는다. `chunks.jsonl`만 있어도 Flutter 쪽에서 FTS/BM25 기반 MVP를 붙일 수 있다.

## 실행

Codex 번들 Python을 쓰는 기준이다.

```bash
/Users/hojun/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3 \
  preprocess/build_rag_pack.py \
  --pack-id army_doctrine_core_v1
```

일반 `python3`로 돌려도 되지만 `pypdf`가 있어야 한다.

## 출력 형식

`output/chunks.jsonl`

```json
{"id":"fm_3_0_2022_chunk_0001","doc_id":"fm_3_0_2022","title":"Operations","source_pdf":"FM_3_0_2022.pdf","page_start":1,"page_end":2,"text":"..."}
```

`output/manifest.json`

```json
{
  "pack_id": "army_doctrine_core_v1",
  "documents": [
    {
      "doc_id": "fm_3_0_2022",
      "title": "Operations",
      "source_pdf": "FM_3_0_2022.pdf",
      "chunk_count": 12
    }
  ]
}
```

## 주의

- 스캔 PDF는 OCR이 없으면 텍스트가 잘 안 나온다.
- 전처리 결과가 어색하면 원본 PDF 품질부터 의심하는 편이 빠르다.
- 청크 기준은 보수적으로 잡았다. 더 세밀한 절/문단 번호 추출은 실제 문서 패턴이 생긴 뒤 붙이면 된다.

skipped: 임베딩 생성, add when semantic search가 실제로 필요할 때.
