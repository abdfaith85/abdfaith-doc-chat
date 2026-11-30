# محادثة المستندات العربية — Abdfaith Doc Chat

> **دردشة ذكية مع مستنداتك العربية — اسأل بالعربية، واحصل على إجابة موثّقة بالمصدر.**

> **Chat with your Arabic documents — ask in Arabic, get answers cited to the source.**

---

## 🇸🇦 ما هذا المشروع؟

**Abdfaith Doc Chat** هو نظام محادثة مع المستندات (RAG) مصمّم من الصفر للفرق الصغيرة الناطقة بالعربية.

ارفع ملفات PDF أو Word أو صورًا ممسوحة ضوئيًا، واسأل عن محتواها بالعربية الفصحى أو العامية، فيحصل الفريق على إجابة واضحة مع **الاستشهاد الدقيق** بالصفحة والفقرة التي جاءت منها المعلومة — لا إجابات من فراغ.

يعمل محليًا على جهازك أو خادمك، ويقدّم واجهة **واتساب** كواجهة أمامية مألوفة للفريق، دون الحاجة إلى تدريب أحد على أداة جديدة.

### لمن هذا المشروع؟

- فرق صغيرة وشركات ناشئة لديها عقود وسياسات وأدلة بالعربية.
- مكاتب محاماة واستشارات تبحث داخل ملفات عربية كثيرة.
- مدارس وجامعات وجمعيات لديها أرشيف ورقي ممسوح ضوئيًا.
- أي فريق يريد إجابات موثّقة من مستنداته، لا من الإنترنت.

---

## ✨ لماذا هو أفضل للمستندات العربية؟

معظم أدوات المحادثة مع المستندات الشائعة بُنيت أولًا للإنجليزية، ثم أُضيف العربية لاحقًا. هذا المشروع بُني **للعربية أولًا**:

| المشكلة في الأدوات العامة | الحل هنا |
|---|---|
| تقسيم النص (Chunking) يكسر الجمل العربية عند حدود خاطئة | تقسيم عربي أولًا: يحترم حدود الجمل والفقرات وعلامات الترقيم العربية (۔ ؟ ، ؛) |
| ضعف التعرف الضوئي (OCR) على النص العربي الممسوح | مسار OCR مخصّص للعربية مع تنظيف ما بعد التعرف وإصلاح الأخطاء الشائعة |
| استخراج PDF عربي مشوّه (حروف مقلوبة أو منفصلة) | تطبيع نص عربي كامل: توحيد الألف والياء والتاء المربوطة وإزالة التشكيل الاختياري |
| واجهات LTR لا تناسب القراءة العربية | واجهة RTL كاملة من الأساس، لا ترقيع لاحق |
| إعداد معقّد (Docker وخدمات كثيرة) | تشغيل محلي بسيط بأمر واحد، بدون Docker |
| لا واجهة جوال أصلية | واجهة واتساب: الفريق يسأل من هاتفه مباشرة |

---

## 🚀 الميزات

- **📄 استيعاب متعدد الصيغ:** PDF (نصي وممسوح)، Word (`.docx`)، صور (PNG/JPG) عبر OCR.
- **✂️ تقسيم عربي أولًا:** تقسيم يحافظ على معنى الجملة والفقرة، مع تداخل ذكي.
- **🔍 استرجاع هجين:** بحث دلالي (Embeddings) + بحث بالكلمات المفتاحية، مع إعادة ترتيب النتائج.
- **📎 إجابات موثّقة:** كل إجابة تذكر اسم الملف ورقم الصفحة ونص الاقتباس.
- **💬 واجهة واتساب:** بوت واتساب يسأل ويجيب، مع أوامر بسيطة (`/بحث`، `/مساعدة`).
- **🔒 خصوصية محلية:** المستندات تبقى على جهازك؛ لا تُرفع إلى سحابة طرف ثالث إلا إذا اخترت ذلك.
- **🌐 ثنائي اللغة:** واجهة ورسائل بالعربية أولًا، مع دعم إنجليزي.
- **🧩 قابل للتبديل:** مزوّد النماذج وقاعدة المتجهات قابلان للتبديل من ملف الإعدادات.

---

## ⚡ البدء السريع

### المتطلبات

- Python 3.10 أو أحدث
- (اختياري) Tesseract OCR مع حزمة اللغة العربية (`ara`) للملفات الممسوحة
- (اختياري) مفتاح API لنموذج لغوي، أو نموذج محلي — يُضبط في `config.yaml`

### التثبيت

```bash
git clone https://github.com/abdfaith85/abdfaith-doc-chat.git
cd abdfaith-doc-chat

python -m venv .venv
source .venv/bin/activate   # على Windows: .venv\Scripts\activate

pip install -r requirements.txt

cp config.example.yaml config.yaml
# عدّل config.yaml: اختر مزوّد النماذج ومسار مجلد المستندات
```

### الاستخدام

```bash
# 1) استيعاب المستندات من مجلد
python -m src.main ingest --docs ./docs --index ./data/index

# 2) اسأل من سطر الأوامر
python -m src.main ask "ما هي شروط فسخ العقد؟" --index ./data/index

# 3) شغّل خادم API المحلي
python -m src.main serve --host 127.0.0.1 --port 8000

# 4) شغّل بوت واتساب (يحتاج إعداد مزوّد واتساب في config.yaml)
python -m src.main whatsapp
```

> **ملاحظة:** يعمل الهيكل الأساسي بدون مفاتيح API: الاستيعاب والتقسيم والاسترجاع بالكلمات المفتاحية تعمل محليًا. الإجابات التوليدية تحتاج مزوّد نموذج مضبوطًا في `config.yaml`؛ وبدونه يعمل وضع «الاقتباس فقط» الذي يعيد أفضل المقاطع المسترجعة مع مصادرها.

---

## 📁 بنية المشروع

```
abdfaith-doc-chat/
├── README.md
├── ARCHITECTURE.md
├── LICENSE
├── .gitignore
├── requirements.txt
├── config.example.yaml
└── src/
    ├── __init__.py
    ├── main.py          # واجهة سطر الأوامر والخادم
    ├── ingest.py        # قراءة PDF / Word / صور + OCR عربي
    ├── chunking.py      # تقسيم عربي أولًا
    ├── retrieval.py     # فهرس واسترجاع هجين
    ├── chat.py          # توليد إجابات موثّقة
    └── whatsapp_bot.py  # واجهة واتساب
```

---

## 🗺️ خارطة الطريق

- [ ] واجهة ويب RTL بسيطة لرفع الملفات والأسئلة
- [ ] دعم Excel وPowerPoint العربي
- [ ] تقييم جودة OCR وإعادة المحاولة التلقائية للصفحات الضعيفة
- [ ] ذاكرة محادثة لكل فريق / مشروع
- [ ] تصدير الإجابات إلى PDF موثّق
- [ ] دعم نماذج عربية محلية بالكامل دون إنترنت
- [ ] لوحة تحكم لإحصاءات الاستخدام والأسئلة الشائعة

---

## 🤝 المساهمة

المساهمات مرحّب بها. افتح Issue أولًا لوصف الفكرة أو الخطأ، ثم أرسل Pull Request صغيرًا ومركّزًا. يُرجى كتابة رسائل الالتزام بالعربية أو الإنجليزية بوضوح.

---

## 📄 الرخصة

MIT — انظر ملف [LICENSE](LICENSE).

---

# Abdfaith Doc Chat (English)

> **Chat with your Arabic documents — ask in Arabic, get answers cited to the source.**

## What is it?

**Abdfaith Doc Chat** is a retrieval-augmented generation (RAG) chat system built from scratch for small Arabic-speaking teams.

Upload Arabic PDFs, Word files, or scanned images, ask about them in Arabic, and get a clear answer with a **precise citation** — file name, page number, and quoted passage. No answers from thin air.

It runs locally on your machine or server, and offers a **WhatsApp bot** as the front-end your team already knows — no new tool to learn.

### Who is it for?

- Small teams and startups with Arabic contracts, policies, and manuals.
- Law and consulting offices searching large Arabic archives.
- Schools, universities, and associations with scanned paper archives.
- Any team that wants sourced answers from its own documents, not from the web.

## Why better for Arabic documents?

Most popular document-chat tools were built for English first, with Arabic added later. This project is **Arabic-first**:

| Problem in general tools | Solution here |
|---|---|
| Chunking breaks Arabic sentences at wrong boundaries | Arabic-first chunking: respects Arabic sentence, paragraph, and punctuation boundaries (۔ ؟ ، ؛) |
| Weak Arabic OCR on scanned text | Dedicated Arabic OCR path with post-cleanup and common-error repair |
| Garbled Arabic PDF extraction (reversed or split letters) | Full Arabic text normalisation: unified alef/ya/ta-marbuta, optional diacritic stripping |
| LTR interfaces that don't fit Arabic reading | Full RTL interface from the start, not a retrofit |
| Complex setup (Docker and many services) | Simple local run with one command, no Docker |
| No native mobile interface | WhatsApp front-end: the team asks from its phones directly |

## Features

- **Multi-format ingest:** PDF (text and scanned), Word (`.docx`), images (PNG/JPG) via OCR.
- **Arabic-first chunking:** preserves sentence and paragraph meaning, with smart overlap.
- **Hybrid retrieval:** semantic search (embeddings) + keyword search, with re-ranking.
- **Cited answers:** every answer names the file, page, and quoted text.
- **WhatsApp front-end:** a bot with simple commands (`/search`, `/help`).
- **Local privacy:** documents stay on your machine; nothing is uploaded to a third-party cloud unless you choose so.
- **Bilingual:** Arabic-first interface and messages, with English support.
- **Swappable:** the LLM provider and vector store are swappable from the config file.

## Quick start

Requirements: Python 3.10+, optionally Tesseract OCR with the Arabic (`ara`) language pack for scanned files, and optionally an LLM API key or a local model — set in `config.yaml`.

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp config.example.yaml config.yaml
# Edit config.yaml: choose your model provider and documents folder

python -m src.main ingest --docs ./docs --index ./data/index
python -m src.main ask "ما هي شروط فسخ العقد؟" --index ./data/index
python -m src.main serve --host 127.0.0.1 --port 8000
python -m src.main whatsapp
```

> The skeleton works without API keys: ingest, chunking, and keyword retrieval run locally. Generative answers need a model provider set in `config.yaml`; without one, "quote-only" mode returns the best retrieved passages with their sources.

See [ARCHITECTURE.md](ARCHITECTURE.md) for the Arabic OCR and chunking design.

## License

MIT — see [LICENSE](LICENSE).
