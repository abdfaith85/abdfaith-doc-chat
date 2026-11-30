# نسخة الجوال — MOBILE.md

> **تطبيق Flutter واحد لـ Android و iOS** — نفس محادثة المستندات العربية، من الهاتف.

> **One Flutter app for Android and iOS** — the same Arabic document chat, from your phone.

---

## 🇸🇦 ما هذا؟

تطبيق جوال أصلي مبني بـ Flutter يعمل على **Android و iOS** من قاعدة كود واحدة، ويتصل بخادم Abdfaith Doc Chat نفسه (FastAPI). ارفع مستنداتك العربية من هاتفك، واسأل عنها بالعربية، واحصل على إجابة موثّقة: اسم الملف، رقم الصفحة، ونص الاقتباس — تمامًا كما في الخادم وبوت واتساب.

الكود كله في مجلد [`mobile/`](mobile/)، وجميع ملفاته أصلية كُتبت لهذا المشروع.

## المتطلبات

| للبناء | المطلوب |
|---|---|
| عام | Flutter SDK ‏3.22+ (ومعه Dart ‏3.4+) |
| Android | Android SDK + Android Studio، وجهاز أو محاكي Android (API 21+) |
| iOS | macOS + Xcode 15+ + CocoaPods، وجهاز iPhone أو محاكي (iOS 12.0+)، وحساب Apple Developer للتثبيت على جهاز حقيقي أو النشر |
| الخادم | خادم Abdfaith Doc Chat يعمل على الشبكة نفسها (انظر أدناه) |

## تشغيل الخادم أولًا

التطبيق واجهة فقط — الاستيعاب والفهرسة والإجابة تجري على الخادم:

```bash
# من جذر المشروع
python -m src.main ingest --docs ./docs --index ./data/index
python -m src.main serve --host 0.0.0.0 --port 8000
```

> استخدم `0.0.0.0` حتى يقبل الخادم الاتصال من الهاتف (وليس `127.0.0.1` فقط).

## التشغيل (وضع التطوير)

```bash
cd mobile
flutter pub get
flutter run
```

ثم في التطبيق: **الإعدادات** ← أدخل عنوان الخادم ← «اختبار الاتصال» ← «حفظ الإعدادات».

عناوين الخادم حسب الحالة:

| الحالة | العنوان |
|---|---|
| محاكي Android | `http://10.0.2.2:8000` (لأن `127.0.0.1` داخل المحاكي يعني المحاكي نفسه) |
| محاكي iOS | `http://127.0.0.1:8000` |
| جهاز حقيقي (Android أو iOS) | عنوان IP الشبكة المحلية لحاسوبك، مثل `http://192.168.1.10:8000` |

## بناء Android

```bash
cd mobile
flutter build apk --release            # ملف APK واحد للتثبيت المباشر
# أو: flutter build appbundle --release  # حزمة Google Play
```

- المخرجات: `build/app/outputs/flutter-apk/app-release.apk`
- معرّف الحزمة: `com.abdfaith.docchat`
- **التوقيع للإصدار:** أنشئ مفتاح توقيع وملف `android/key.properties` (لا يُرفع إلى Git أبدًا)، ثم أعد البناء. انظر [تعليمات Flutter للتوقيع](https://docs.flutter.dev/deployment/android).

## بناء iOS

```bash
cd mobile
flutter build ios --release
# ثم افتح ios/Runner.xcworkspace في Xcode: Product ← Archive للنشر
```

- معرّف الحزمة: `com.abdfaith.docchat`
- أول تثبيت للتبعيات: `cd ios && pod install`
- يحتاج حساب Apple Developer للتثبيت على جهاز حقيقي أو النشر على App Store.

## تكافؤ الميزات (Feature parity)

نفس قدرات الخادم، من الهاتف:

| الميزة | الخادم / واتساب | تطبيق الجوال |
|---|---|---|
| رفع PDF / Word / صور ممسوحة | `ingest` (سطر أوامر) | منتقي ملفات من الهاتف |
| سؤال بالعربية | `ask` / بوت واتساب | شاشة المحادثة |
| إجابة موثّقة (ملف + صفحة + اقتباس) | نعم | نعم — بطاقات مصادر تحت كل إجابة |
| وضع الاقتباس فقط (بدون نموذج لغوي) | نعم | نعم — يعرضه الخادم في حقل `mode` |
| خصوصية محلية | المستندات على خادمك | لا مفاتيح API في التطبيق أبدًا |

## ملاحظات العربية و RTL

- الواجهة **عربية أولًا** بالكامل: `locale: ar` و `Directionality(textDirection: rtl)` في `lib/main.dart`، مع دعم إنجليزي ثانوي.
- النصوص والأسئلة بالعربية الفصحى؛ حقول الإدخال باتجاه RTL، وحقل عنوان الخادم وحده LTR لأنه URL.
- الاستشهادات تعرض بصيغة الخادم نفسها: «`اسم الملف — صفحة X`».

## ملاحظة OCR

الـ OCR العربي (Tesseract بحزمة `ara`) يعمل على **الخادم** عند استيعاب الملفات الممسوحة، لا داخل التطبيق. التطبيق يرفع الصورة كما هي، والخادم يستخرج نصها، ينظّفه، ويقطّعه تقسيمًا عربيًا أولًا ثم يفهرسه. لا حاجة لأي مكتبة OCR على الهاتف، ولا لأي إذن كاميرا إجباري (الكاميرا مذكورة في `Info.plist` فقط إن أراد المستخدم التقاط صورة مستند مستقبلًا).

## ⚠️ فجوة معروفة: الرفع وقائمة المستندات

خادم المشروع الحالي (`src/main.py`) يقدّم نقطتين فقط: `GET /health` و `POST /ask`. **لا توجد نقطة رفع أو قائمة مستندات بعد** (`POST /documents/upload` و `GET /documents` مخططتان في عميل التطبيق لكن الخادم لا يقدّمهما).

ماذا يفعل التطبيق عند غيابهما؟

- **الرفع:** يحاول `POST /documents/upload`، وعند 404 يشرح للمستخدم إضافة المستند من الخادم بأمر `ingest` ثم إعادة تشغيل الخادم.
- **القائمة:** تعيد قائمة فارغة، وتعرض الشاشة رسالة توضيحية.
- **السؤال والاستشهادات:** تعمل كاملة عبر `POST /ask` — وهذه هي الميزة الأساسية.
- **الوضع التجريبي:** يعمل دون خادم أصلًا (مستند عيّنة + إجابة جاهزة موثّقة).

لإغلاق الفجوة يلزم إضافة نقطتي `/documents/upload` و `GET /documents` إلى `src/main.py` في الخادم (تعديل على ملف موجود — لم يُعمل هنا لأن المهمة إضافة ملفات فقط).

## بنية مجلد الجوال

```
mobile/
├── pubspec.yaml
├── README.md
├── lib/
│   ├── main.dart
│   ├── models/      document.dart · chat_message.dart · citation.dart
│   ├── services/    api_client.dart
│   └── screens/     documents_screen.dart · chat_screen.dart · settings_screen.dart
├── android/         AndroidManifest.xml · build.gradle · MainActivity.kt
└── ios/             Info.plist · AppDelegate.swift · Podfile · Runner.xcodeproj
```

---

## Mobile (English summary)

A single Flutter app for **Android and iOS** that talks to the same Abdfaith Doc Chat server (FastAPI). Upload Arabic documents from your phone, ask in Arabic, and get cited answers — file name, page number, and quoted passage — just like the server and the WhatsApp bot.

**Requirements:** Flutter 3.22+; Android SDK + Android Studio (Android); macOS + Xcode 15+ + CocoaPods (iOS); a running Doc Chat server on the same network.

**Run:** `cd mobile && flutter pub get && flutter run`, then enter the server URL in Settings (Android emulator: `http://10.0.2.2:8000`; iOS simulator: `http://127.0.0.1:8000`; real device: your computer's LAN IP).

**Build Android:** `flutter build apk --release` (or `appbundle`). Package ID: `com.abdfaith.docchat`. **Build iOS:** `flutter build ios --release`, then archive in Xcode. Bundle ID: `com.abdfaith.docchat`.

**Feature parity:** same Arabic RAG and cited answers as the server; quote-only mode is shown from the server's `mode` field; no API keys in the app — the server URL only, stored locally on the device.

**Arabic-first RTL:** full RTL interface (`locale: ar`), Arabic-first strings, server-format citations ("`file — page N`").

**OCR note:** Arabic OCR (Tesseract `ara`) runs on the **server** during ingest, not on the phone. The app uploads the image as-is; the server extracts, cleans, chunks, and indexes it.

**Known gap:** the current server (`src/main.py`) only exposes `GET /health` and `POST /ask` — there is no upload or document-list endpoint yet. The app tries the planned `POST /documents/upload` and `GET /documents` endpoints and, when they return 404, explains how to add documents from the server with the `ingest` command. Asking and citations work fully via `POST /ask`, and Demo Mode works with no server at all. Closing the gap needs adding those two endpoints to `src/main.py`.

