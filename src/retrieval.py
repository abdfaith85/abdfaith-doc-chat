"""Hybrid retrieval: keyword (TF-IDF) always available, semantic optional.

The keyword index needs no external model, so the skeleton works right
after install. When ``sentence-transformers`` + FAISS are installed and
an embedding model is configured, semantic scores are blended in and
results are re-ranked, favouring chunks that appear in both lists.
"""

from __future__ import annotations

import json
import math
import re
from collections import Counter
from dataclasses import dataclass
from pathlib import Path

from .chunking import Chunk
from .ingest import normalise_arabic

_TOKEN = re.compile(r"[\u0600-\u06ff\w]+")


@dataclass
class Hit:
    chunk: Chunk
    score: float
    method: str  # "keyword" | "semantic" | "hybrid"

    def to_dict(self) -> dict:
        return {"score": round(self.score, 4), "method": self.method,
                **self.chunk.to_dict()}


def _tokens(text: str) -> list[str]:
    return _TOKEN.findall(normalise_arabic(text))


class Index:
    """A small JSON-persisted hybrid index over chunks."""

    def __init__(self, chunks: list[Chunk] | None = None) -> None:
        self.chunks: list[Chunk] = list(chunks or [])
        self._doc_freq: Counter[str] = Counter()
        self._doc_tokens: list[Counter[str]] = []
        if self.chunks:
            self._build_keyword()

    # -- building ----------------------------------------------------------
    def _build_keyword(self) -> None:
        self._doc_tokens = [Counter(_tokens(c.text)) for c in self.chunks]
        self._doc_freq = Counter()
        for tokens in self._doc_tokens:
            self._doc_freq.update(tokens.keys())

    def add(self, chunks: list[Chunk]) -> None:
        self.chunks.extend(chunks)
        self._build_keyword()

    # -- search ------------------------------------------------------------
    def search_keyword(self, query: str, top_k: int = 5) -> list[Hit]:
        """TF-IDF cosine-ish ranking over normalised Arabic tokens."""
        query_tokens = Counter(_tokens(query))
        if not query_tokens or not self.chunks:
            return []
        n_docs = len(self.chunks)
        scores: list[tuple[float, int]] = []
        for i, doc_tokens in enumerate(self._doc_tokens):
            score = 0.0
            for token, q_count in query_tokens.items():
                if token not in doc_tokens:
                    continue
                idf = math.log(1 + n_docs / (1 + self._doc_freq[token]))
                score += q_count * doc_tokens[token] * idf
            norm = math.sqrt(sum(v * v for v in doc_tokens.values())) or 1.0
            scores.append((score / norm, i))
        scores.sort(reverse=True)
        return [Hit(self.chunks[i], s, "keyword") for s, i in scores[:top_k] if s > 0]

    def search_semantic(self, query: str, top_k: int = 5,
                        model_name: str = "") -> list[Hit]:
        """Semantic search. Returns [] when embeddings are unavailable."""
        try:
            from sentence_transformers import SentenceTransformer  # type: ignore
            import numpy as np  # type: ignore
        except ImportError:
            return []
        if not model_name or not self.chunks:
            return []
        model = SentenceTransformer(model_name)
        texts = [c.text for c in self.chunks]
        embeddings = model.encode(texts, normalize_embeddings=True)
        query_vec = model.encode([query], normalize_embeddings=True)[0]
        sims = embeddings @ query_vec
        order = np.argsort(-sims)[:top_k]
        return [Hit(self.chunks[int(i)], float(sims[int(i)]), "semantic")
                for i in order if sims[int(i)] > 0]

    def search(self, query: str, top_k: int = 5, *,
               mode: str = "hybrid", embedding_model: str = "",
               min_score: float = 0.0) -> list[Hit]:
        """Hybrid search: merge keyword + semantic, boost overlap, re-rank."""
        if mode == "keyword":
            hits = self.search_keyword(query, top_k)
        elif mode == "semantic":
            hits = self.search_semantic(query, top_k, embedding_model)
        else:
            keyword = self.search_keyword(query, top_k * 2)
            semantic = self.search_semantic(query, top_k * 2, embedding_model)
            merged: dict[int, Hit] = {}
            for hit in keyword + semantic:
                key = hit.chunk.chunk_index
                if key in merged:
                    merged[key].score += hit.score * 0.5
                    merged[key].method = "hybrid"
                else:
                    merged[key] = Hit(hit.chunk, hit.score, hit.method)
            hits = sorted(merged.values(), key=lambda h: h.score, reverse=True)[:top_k]
        return [h for h in hits if h.score >= min_score]

    # -- persistence -------------------------------------------------------
    def save(self, path: Path | str) -> Path:
        path = Path(path)
        path.mkdir(parents=True, exist_ok=True)
        (path / "chunks.json").write_text(
            json.dumps([c.to_dict() for c in self.chunks],
                       ensure_ascii=False, indent=2), encoding="utf-8")
        return path

    @classmethod
    def load(cls, path: Path | str) -> "Index":
        data = json.loads((Path(path) / "chunks.json").read_text(encoding="utf-8"))
        return cls([Chunk.from_dict(item) for item in data])
