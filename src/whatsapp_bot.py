"""WhatsApp front-end (stub, provider-swappable).

Receives an incoming WhatsApp message, asks ``chat.answer_question``,
and replies with the cited answer. The provider (Twilio or Meta Cloud
API) is chosen in ``config.yaml``; tokens come from environment
variables only — never from the config file or chat.

Commands:
- ``/بحث <سؤال>`` or any plain message — ask the documents.
- ``/مساعدة`` — show instructions.
- ``/مصادر`` — re-send the sources of the last answer (per sender).

Run behind the webhook in ``main.py serve``; the provider calls
``handle_incoming`` with the sender id and message text.
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field

from .chat import Answer, answer_question
from .retrieval import Index

HELP_TEXT = (
    "السلام عليكم! أنا بوت مستندات الفريق.\n"
    "أرسل سؤالك عن المستندات وسأجيبك مع ذكر المصدر.\n\n"
    "الأوامر:\n"
    "• /بحث <سؤال> — ابحث في المستندات\n"
    "• /مساعدة — عرض هذه التعليمات\n"
    "• /مصادر — إعادة عرض مصادر آخر إجابة"
)


@dataclass
class WhatsAppBot:
    index: Index
    llm: dict | None = None
    top_k: int = 5
    _last_answer: dict[str, Answer] = field(default_factory=dict)

    # -- message handling --------------------------------------------------
    def handle_incoming(self, sender: str, text: str) -> str:
        """Route one incoming message and return the reply text."""
        text = (text or "").strip()
        if not text:
            return "أرسل سؤالك وسأجيبك."
        if text in ("/مساعدة", "/help", "مساعدة"):
            return HELP_TEXT
        if text in ("/مصادر", "/sources"):
            answer = self._last_answer.get(sender)
            if not answer or not answer.citations:
                return "لا توجد مصادر بعد — اسأل سؤالًا أولًا."
            return "مصادر آخر إجابة:\n" + "\n".join(f"• {c}" for c in answer.citations)
        question = text
        for prefix in ("/بحث", "/search"):
            if text.startswith(prefix):
                question = text[len(prefix):].strip()
                break
        if not question:
            return "اكتب سؤالك بعد /بحث، مثال: /بحث ما هي شروط فسخ العقد؟"
        answer = answer_question(self.index, question, top_k=self.top_k, llm=self.llm)
        self._last_answer[sender] = answer
        reply = answer.text
        if answer.citations:
            reply += "\n\nالمصادر:\n" + "\n".join(f"• {c}" for c in answer.citations)
        return reply

    # -- sending (provider hook) -------------------------------------------
    def send_message(self, to: str, text: str) -> None:
        """Send via the configured provider. Override per provider.

        This stub logs the reply; wire it to Twilio / Meta Cloud API
        with ``WHATSAPP_API_TOKEN`` from the environment.
        """
        token = os.environ.get("WHATSAPP_API_TOKEN", "")
        provider = os.environ.get("WHATSAPP_PROVIDER", "")
        if not token or not provider:
            print(f"[whatsapp -> {to}] {text}")
            return
        # Provider call goes here, e.g. httpx.post to the provider's
        # messages endpoint with the token. Kept minimal on purpose:
        # each provider's exact endpoint/shape belongs in its adapter.
        raise NotImplementedError(
            f"WhatsApp provider '{provider}' is not wired yet — "
            "implement send_message for it in whatsapp_bot.py.")
