#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import re
from collections import Counter
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Iterable

from pypdf import PdfReader


SCRIPT_DIR = Path(__file__).resolve().parent
INPUT_DIR = SCRIPT_DIR / "input_pdfs"
OUTPUT_DIR = SCRIPT_DIR / "output"


@dataclass
class PageText:
    page_number: int
    text: str


@dataclass
class Paragraph:
    page_number: int
    text: str


def slugify(value: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", value.lower()).strip("_")


def normalize_text(text: str) -> str:
    text = text.replace("\x00", " ")
    text = text.replace("\r", "\n")
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text.strip()


def repeated_margin_lines(pages: list[PageText]) -> tuple[set[str], set[str]]:
    if len(pages) < 3:
        return set(), set()

    first_counter: Counter[str] = Counter()
    last_counter: Counter[str] = Counter()
    for page in pages:
        lines = [line.strip() for line in page.text.splitlines() if line.strip()]
        if not lines:
            continue
        first_counter[lines[0]] += 1
        last_counter[lines[-1]] += 1

    threshold = max(3, len(pages) // 2)
    headers = {line for line, count in first_counter.items() if count >= threshold}
    footers = {line for line, count in last_counter.items() if count >= threshold}
    return headers, footers


def strip_margins(text: str, headers: set[str], footers: set[str]) -> str:
    lines = [line.strip() for line in text.splitlines()]
    if lines and lines[0] in headers:
        lines = lines[1:]
    if lines and lines[-1] in footers:
        lines = lines[:-1]
    return "\n".join(lines).strip()


def extract_pages(pdf_path: Path) -> tuple[str, list[PageText]]:
    reader = PdfReader(str(pdf_path))
    metadata = reader.metadata or {}
    title = (metadata.get("/Title") or pdf_path.stem).strip()

    pages: list[PageText] = []
    for index, page in enumerate(reader.pages, start=1):
        raw = page.extract_text() or ""
        text = normalize_text(raw)
        if text:
            pages.append(PageText(page_number=index, text=text))

    headers, footers = repeated_margin_lines(pages)
    cleaned_pages = [
        PageText(
            page_number=page.page_number,
            text=normalize_text(strip_margins(page.text, headers, footers)),
        )
        for page in pages
        if page.text
    ]
    cleaned_pages = [page for page in cleaned_pages if page.text]
    return title, cleaned_pages


def page_to_paragraphs(page: PageText) -> list[Paragraph]:
    blocks = re.split(r"\n\s*\n", page.text)
    paragraphs = []
    for block in blocks:
        text = normalize_text(block)
        if len(text) >= 40:
            paragraphs.append(Paragraph(page_number=page.page_number, text=text))
    return paragraphs


def chunk_paragraphs(
    paragraphs: Iterable[Paragraph],
    target_chars: int,
    overlap_chars: int,
) -> list[dict]:
    para_list = list(paragraphs)
    chunks: list[dict] = []
    buffer: list[Paragraph] = []
    current_chars = 0

    for paragraph in para_list:
        addition = len(paragraph.text) + 2
        if buffer and current_chars + addition > target_chars:
            chunks.append(build_chunk(buffer))
            buffer = overlap_tail(buffer, overlap_chars)
            current_chars = sum(len(item.text) + 2 for item in buffer)
        buffer.append(paragraph)
        current_chars += addition

    if buffer:
        chunks.append(build_chunk(buffer))

    return chunks


def overlap_tail(paragraphs: list[Paragraph], overlap_chars: int) -> list[Paragraph]:
    carried: list[Paragraph] = []
    total = 0
    for paragraph in reversed(paragraphs):
        carried.insert(0, paragraph)
        total += len(paragraph.text) + 2
        if total >= overlap_chars:
            break
    return carried


def build_chunk(paragraphs: list[Paragraph]) -> dict:
    text = "\n\n".join(paragraph.text for paragraph in paragraphs)
    return {
        "page_start": paragraphs[0].page_number,
        "page_end": paragraphs[-1].page_number,
        "text": text,
    }


def build_pack(pack_id: str, target_chars: int, overlap_chars: int) -> None:
    pdf_files = sorted(INPUT_DIR.glob("*.pdf"))
    if not pdf_files:
        raise SystemExit(f"No PDFs found in {INPUT_DIR}")

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    chunk_path = OUTPUT_DIR / "chunks.jsonl"
    manifest_path = OUTPUT_DIR / "manifest.json"

    manifest = {
        "pack_id": pack_id,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "documents": [],
    }

    total_chunks = 0
    with chunk_path.open("w", encoding="utf-8") as chunk_file:
        for pdf_path in pdf_files:
            doc_id = slugify(pdf_path.stem)
            title, pages = extract_pages(pdf_path)
            paragraphs = [p for page in pages for p in page_to_paragraphs(page)]
            chunks = chunk_paragraphs(paragraphs, target_chars=target_chars, overlap_chars=overlap_chars)

            for index, chunk in enumerate(chunks, start=1):
                row = {
                    "id": f"{doc_id}_chunk_{index:04d}",
                    "doc_id": doc_id,
                    "title": title,
                    "source_pdf": pdf_path.name,
                    "page_start": chunk["page_start"],
                    "page_end": chunk["page_end"],
                    "text": chunk["text"],
                }
                chunk_file.write(json.dumps(row, ensure_ascii=True) + "\n")

            manifest["documents"].append(
                {
                    "doc_id": doc_id,
                    "title": title,
                    "source_pdf": pdf_path.name,
                    "page_count": len(pages),
                    "paragraph_count": len(paragraphs),
                    "chunk_count": len(chunks),
                }
            )
            total_chunks += len(chunks)

    manifest["chunk_count"] = total_chunks
    with manifest_path.open("w", encoding="utf-8") as manifest_file:
        json.dump(manifest, manifest_file, ensure_ascii=True, indent=2)
        manifest_file.write("\n")

    print(f"Built pack '{pack_id}' with {total_chunks} chunks from {len(pdf_files)} PDFs.")


def self_check() -> None:
    paragraphs = [
        Paragraph(page_number=1, text="A" * 120),
        Paragraph(page_number=1, text="B" * 120),
        Paragraph(page_number=2, text="C" * 120),
    ]
    chunks = chunk_paragraphs(paragraphs, target_chars=200, overlap_chars=80)
    assert slugify("FM 3-0 (2022)") == "fm_3_0_2022"
    assert len(chunks) == 3
    assert chunks[0]["page_start"] == 1
    assert chunks[-1]["page_end"] == 2
    print("self-check ok")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Build a local RAG pack from PDFs.")
    parser.add_argument("--pack-id", default="local_rag_pack")
    parser.add_argument("--chunk-chars", type=int, default=1800)
    parser.add_argument("--overlap-chars", type=int, default=250)
    parser.add_argument("--self-check", action="store_true")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    if args.self_check:
        self_check()
        return
    build_pack(
        pack_id=args.pack_id,
        target_chars=args.chunk_chars,
        overlap_chars=args.overlap_chars,
    )


if __name__ == "__main__":
    main()
