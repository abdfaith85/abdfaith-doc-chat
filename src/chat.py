"""Cited answers: ground every claim in retrieved chunks.

Two modes:
- ``generate`` — an LLM provider answers from the retrieved chunks only.
  The prompt forbids inventing facts; unknown answers say "لا أعرف".
- ``quote-only`` — no LLM configured: return the best retrieved passages
  with their citations. Useful for exact search without generation.
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field

from .retrieval import Hit, Index

SYSTEM_PROMPT = (
    "أنت مساعد يجيب عن أسئلة الفريق اعتمادًا على المقاطع المرفقة فقط. "
    "أجب بالعربية الفصحى الواضحة. اربط كل معلومة جوهرية بمصدرها بصيغة "
    "[اسم الملف، صفحة X]. إذا لم تجد الإجابة في المقاطع، قل: "
    "«لا أجد هذه المعلومة في المستندات المرفقة» ولا تخمّن."
)


@dataclass
class Answer:
    question: str
    text: str
    citations: list[str] = field(default_factory=list)
    hits: list[Hit] = field(default_factory=list)
    mode: str = "quote-only"

    def to_dict(self) -> dict:
        return {"question": self.question, "text": self.text,
                "citations": self.citations, "mode": self.mode,
                "sources": [h.to_dict() for h in self.hits]}


def _format_context(hits: list[Hit]) -> str:
    blocks = []
    for i, hit in enumerate(hits, start=1):
        blocks.append(f"[مقطع {i} — {hit.chunk.citation()}]\n{hit.chunk.text}")
    return "\n\n".join(blocks)


def _quote_only_answer(question: str, hits: list[Hit]) -> Answer:
    if not hits:
        return Answer(question=question,
                      text="لا أجد هذه المعلومة في المستندات المرفقة.",
                      mode="quote-only")
    lines = ["إليك أقرب المقاطع ذات الصلة من مستنداتك:\n"]
    for hit in hits:
        lines.append(f"— «{hit.chunk.text}»\n  المصدر: {hit.chunk.citation()}")
    return Answer(question=question, text="\n\n".join(lines),
                  citations=[h.chunk.citation() for h in hits],
                  hits=hits, mode="quote-only")


def _llm_answer(question: str, hits: list[Hit], *, base_url: str,
                model: str, temperature: float = 0.2,
                max_tokens: int = 800) -> Answer:
    """Call an OpenAI-compatible chat API. Key comes from the environment."""
    import httpx

    api_key = os.environ.get("DOC_CHAT_API_KEY", "")
    if not api_key:
        raise RuntimeError("DOC_CHAT_API_KEY is not set in the environment.")
    prompt = (f"{SYSTEM_PROMPT}\n\nالمقاطع:\n{_format_context(hits)}\n\n"
              f"السؤال: {question}\nالإجابة:")
    response = httpx.post(
        f"{base_url.rstrip('/')}/chat/completions",
        headers={"Authorization": f"Bearer {api_key}"},
        json={"model": model, "temperature": temperature,
              "max_tokens": max_tokens,
              "messages": [{"role": "user", "content": prompt}]},
        timeout=60,
    )
    response.raise_for_status()
    text = response.json()["choices"][0]["message"]["content"].strip()
    return Answer(question=question, text=text,
                  citations=[h.chunk.citation() for h in hits],
                  hits=hits, mode="generate")


def answer_question(index: Index, question: str, *, top_k: int = 5,
                    mode: str = "hybrid", embedding_model: str = "",
                    llm: dict | None = None) -> Answer:
    """Retrieve, then answer — generated if an LLM is configured, else quotes."""
    hits = index.search(question, top_k=top_k, mode=mode,
                        embedding_model=embedding_model)
    if not hits:
        return Answer(question=question,
                      text="لا أجد هذه المعلومة في المستندات المرفقة.",
                      mode="quote-only")
    if llm and llm.get("provider"):
        try:
            return _llm_answer(question, hits, base_url=llm.get("base_url", ""),
                               model=llm.get("model", ""),
                               temperature=float(llm.get("temperature", 0.2)),
                               max_tokens=int(llm.get("max_tokens", 800)))
        except Exception:
            # Never fail the user for an LLM error: fall back to quotes.
            return _quote_only_answer(question, hits)
    return _quote_only_answer(question, hits)
