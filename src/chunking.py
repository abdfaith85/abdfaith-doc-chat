"""Arabic-first chunking.

Meaning first, size second: split into paragraphs, then sentences on
Arabic punctuation, then assemble up to ``max_chars`` with overlap.
Every chunk keeps its file / page / paragraph location for citations.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

from .ingest import Page

# Arabic sentence boundaries — keep the punctuation with its sentence.
_SENTENCE_END = re.compile(r"(?<=[۔\.؟!؛])\s+")
# Last-resort split points inside an over-long sentence.
_COMMA_SPLIT = re.compile(r"(?<=[،؛])\s+")


@dataclass
class Chunk:
    """One retrievable passage, with its citation metadata."""

    text: str
    source: str
    page_number: int
    paragraph_number: int
    chunk_index: int

    def citation(self) -> str:
        page = f"صفحة {self.page_number}" if self.page_number else "المستند"
        return f"{self.source} — {page}"

    def to_dict(self) -> dict:
        return {
            "text": self.text,
            "source": self.source,
            "page_number": self.page_number,
            "paragraph_number": self.paragraph_number,
            "chunk_index": self.chunk_index,
        }

    @classmethod
    def from_dict(cls, data: dict) -> "Chunk":
        return cls(**data)


def split_sentences(paragraph: str) -> list[str]:
    """Split an Arabic paragraph into sentences, keeping punctuation."""
    parts = [s.strip() for s in _SENTENCE_END.split(paragraph) if s.strip()]
    return parts or ([paragraph.strip()] if paragraph.strip() else [])


def _split_long_sentence(sentence: str, max_chars: int) -> list[str]:
    """Split an over-long sentence at commas, then at the conjunction waaw."""
    if len(sentence) <= max_chars:
        return [sentence]
    parts = [p.strip() for p in _COMMA_SPLIT.split(sentence) if p.strip()]
    out: list[str] = []
    for part in parts:
        if len(part) <= max_chars:
            out.append(part)
        else:
            # Last resort: split on " و " (and) so we never cut mid-word.
            sub = [s.strip() for s in re.split(r"\s+و\s+", part) if s.strip()]
            buf = ""
            for piece in sub:
                candidate = f"{buf} و {piece}".strip(" و") if buf else piece
                if len(candidate) > max_chars and buf:
                    out.append(buf)
                    buf = piece
                else:
                    buf = candidate
            if buf:
                out.append(buf)
    return out or [sentence]


def chunk_page(page: Page, *, max_chars: int = 1200, overlap_chars: int = 200) -> list[Chunk]:
    """Chunk one page: paragraphs -> sentences -> sized chunks with overlap."""
    chunks: list[Chunk] = []
    paragraphs = [p.strip() for p in page.text.split("\n") if p.strip()]
    for para_no, paragraph in enumerate(paragraphs, start=1):
        sentences: list[str] = []
        for sentence in split_sentences(paragraph):
            sentences.extend(_split_long_sentence(sentence, max_chars))
        buf = ""
        for sentence in sentences:
            candidate = f"{buf} {sentence}".strip() if buf else sentence
            if len(candidate) > max_chars and buf:
                chunks.append(_make_chunk(buf, page, para_no, len(chunks)))
                # Overlap: carry the tail of the finished chunk forward.
                buf = buf[-overlap_chars:] + " " + sentence if overlap_chars else sentence
                buf = buf.strip()
            else:
                buf = candidate
        if buf.strip():
            chunks.append(_make_chunk(buf.strip(), page, para_no, len(chunks)))
    return chunks


def _make_chunk(text: str, page: Page, para_no: int, index: int) -> Chunk:
    return Chunk(text=text, source=page.source, page_number=page.page_number,
                 paragraph_number=para_no, chunk_index=index)


def chunk_pages(pages: list[Page], *, max_chars: int = 1200,
                overlap_chars: int = 200) -> list[Chunk]:
    """Chunk a whole ingest result, re-indexing chunks globally."""
    chunks: list[Chunk] = []
    for page in pages:
        for chunk in chunk_page(page, max_chars=max_chars, overlap_chars=overlap_chars):
            chunk.chunk_index = len(chunks)
            chunks.append(chunk)
    return chunks
