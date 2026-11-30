"""CLI + local server for Abdfaith Doc Chat.

Usage:
    python -m src.main ingest --docs ./docs --index ./data/index
    python -m src.main ask "ما هي شروط فسخ العقد؟" --index ./data/index
    python -m src.main serve --host 127.0.0.1 --port 8000
    python -m src.main whatsapp

Configuration: copy config.example.yaml to config.yaml and edit it.
Secrets (API keys, WhatsApp tokens) come from environment variables only.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import yaml

from .chat import answer_question
from .chunking import chunk_pages
from .ingest import ingest_folder
from .retrieval import Index
from .whatsapp_bot import WhatsAppBot


def load_config(path: Path | None = None) -> dict:
    path = path or Path("config.yaml")
    if not path.exists():
        return {}
    return yaml.safe_load(path.read_text(encoding="utf-8")) or {}


def _index_or_exit(index_path: str) -> Index:
    path = Path(index_path)
    if not (path / "chunks.json").exists():
        print(f"لا يوجد فهرس في {index_path}. شغّل أولًا: "
              f"python -m src.main ingest --docs ./docs --index {index_path}",
              file=sys.stderr)
        raise SystemExit(1)
    return Index.load(path)


def cmd_ingest(args: argparse.Namespace, config: dict) -> int:
    ingest_cfg = config.get("ingest", {})
    chunk_cfg = config.get("chunking", {})
    result = ingest_folder(args.docs, ocr_enabled=bool(ingest_cfg.get("ocr_enabled", True)))
    chunks = chunk_pages(result.pages,
                         max_chars=int(chunk_cfg.get("max_chars", 1200)),
                         overlap_chars=int(chunk_cfg.get("overlap_chars", 200)))
    index = Index(chunks)
    index.save(args.index)
    print(f"تم استيعاب {len(result.pages)} صفحة من {args.docs}")
    print(f"تم إنشاء {len(chunks)} مقطعًا في {args.index}")
    flagged = [p for p in result.pages if p.needs_review]
    if flagged:
        print(f"تنبيه: {len(flagged)} صفحة تحتاج مراجعة (OCR ضعيف):")
        for page in flagged[:10]:
            print(f"  - {page.source} صفحة {page.page_number}")
    if result.skipped:
        print("ملفات تم تخطيها:")
        for item in result.skipped:
            print(f"  - {item}")
    return 0


def cmd_ask(args: argparse.Namespace, config: dict) -> int:
    retrieval = config.get("retrieval", {})
    index = _index_or_exit(args.index)
    answer = answer_question(
        index, args.question,
        top_k=int(retrieval.get("top_k", 5)),
        mode=str(retrieval.get("mode", "hybrid")),
        embedding_model=str(retrieval.get("embedding_model", "")),
        llm=config.get("llm") or None,
    )
    print(answer.text)
    if answer.citations:
        print("\nالمصادر:")
        for citation in answer.citations:
            print(f"  • {citation}")
    print(f"\n[وضع: {answer.mode}]")
    return 0


def cmd_serve(args: argparse.Namespace, config: dict) -> int:
    try:
        import uvicorn
        from fastapi import FastAPI
    except ImportError:
        print("الخادم يحتاج fastapi و uvicorn: pip install -r requirements.txt",
              file=sys.stderr)
        return 1
    retrieval = config.get("retrieval", {})
    index = _index_or_exit(args.index)
    bot = WhatsAppBot(index, llm=config.get("llm") or None,
                      top_k=int(retrieval.get("top_k", 5)))
    app = FastAPI(title="Abdfaith Doc Chat")

    @app.get("/health")
    def health() -> dict:
        return {"status": "ok", "chunks": len(index.chunks)}

    @app.post("/ask")
    def ask(payload: dict) -> dict:
        question = str(payload.get("question", "")).strip()
        if not question:
            return {"error": "question is required"}
        return answer_question(index, question,
                               top_k=int(retrieval.get("top_k", 5)),
                               mode=str(retrieval.get("mode", "hybrid")),
                               embedding_model=str(retrieval.get("embedding_model", "")),
                               llm=config.get("llm") or None).to_dict()

    @app.post("/whatsapp/webhook")
    def whatsapp_webhook(payload: dict) -> dict:
        sender = str(payload.get("from", "unknown"))
        text = str(payload.get("text", ""))
        return {"reply": bot.handle_incoming(sender, text)}

    print(f"الخادم يعمل على http://{args.host}:{args.port}")
    uvicorn.run(app, host=args.host, port=args.port)
    return 0


def cmd_whatsapp(args: argparse.Namespace, config: dict) -> int:
    """Interactive WhatsApp-bot loop (for local testing without a webhook)."""
    retrieval = config.get("retrieval", {})
    index = _index_or_exit(args.index)
    bot = WhatsAppBot(index, llm=config.get("llm") or None,
                      top_k=int(retrieval.get("top_k", 5)))
    print("بوت واتساب (وضع تجريبي محلي) — اكتب رسالة، أو 'خروج' للإنهاء.")
    print("ملاحظة: للاستقبال الحقيقي استخدم: python -m src.main serve")
    while True:
        try:
            text = input("واتساب> ").strip()
        except (EOFError, KeyboardInterrupt):
            print("\nتم الإنهاء.")
            return 0
        if text in ("خروج", "exit", "quit"):
            return 0
        print(bot.handle_incoming("local-test", text))
        print("---")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="abdfaith-doc-chat",
        description="Arabic-document RAG chat — اسأل مستنداتك العربية واحصل على إجابة موثّقة.")
    parser.add_argument("--config", default="config.yaml",
                        help="path to config.yaml (default: config.yaml)")
    sub = parser.add_subparsers(dest="command", required=True)

    ingest = sub.add_parser("ingest", help="استيعاب مستندات وبناء الفهرس")
    ingest.add_argument("--docs", required=True, help="مجلد المستندات")
    ingest.add_argument("--index", default="./data/index", help="مسار الفهرس")

    ask = sub.add_parser("ask", help="اسأل سؤالًا واحدًا")
    ask.add_argument("question", help="السؤال بالعربية")
    ask.add_argument("--index", default="./data/index", help="مسار الفهرس")

    serve = sub.add_parser("serve", help="شغّل خادم API المحلي")
    serve.add_argument("--host", default="127.0.0.1")
    serve.add_argument("--port", type=int, default=8000)
    serve.add_argument("--index", default="./data/index", help="مسار الفهرس")

    whatsapp = sub.add_parser("whatsapp", help="بوت واتساب (وضع تجريبي محلي)")
    whatsapp.add_argument("--index", default="./data/index", help="مسار الفهرس")
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    config = load_config(Path(args.config))
    commands = {"ingest": cmd_ingest, "ask": cmd_ask,
                "serve": cmd_serve, "whatsapp": cmd_whatsapp}
    return commands[args.command](args, config)


if __name__ == "__main__":
    raise SystemExit(main())
