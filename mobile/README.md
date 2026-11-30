# تطبيق الجوال — محادثة المستندات العربية

> **تطبيق Flutter واحد يبني Android و iOS معًا** — اسأل مستنداتك العربية من هاتفك واحصل على إجابة موثّقة بالمصدر.

---

## 🇸🇦 الميزات

- **📄 المستندات:** رفع ملفات PDF و Word (`.docx`) والصور الممسوحة (PNG/JPG) من هاتفك، وعرض قائمة المستندات.
- **💬 المحادثة:** اسأل بالعربية واحصل على إجابة مع **الاستشهادات**: اسم الملف، رقم الصفحة، ونص الاقتباس.
- **⚙️ الإعدادات:** عنوان الخادم واسم مساحة العمل، واختبار الاتصال، والوضع التجريبي.
- **🧪 الوضع التجريبي (Demo Mode):** بدون خادم، جرّب التطبيق على مستند عيّنة محلي (عقد عمل) مع إجابة جاهزة موثّقة.
- **🔒 خصوصية:** لا مفاتيح API في التطبيق أبدًا — عنوان الخادم فقط، ويُحفظ محليًا على جهازك.
- **🌐 عربي أولًا:** واجهة RTL كاملة من الأساس.

## المتطلبات

- Flutter SDK ‏3.22 أو أحدث (ومعه Dart ‏3.4 أو أحدث)
- **لـ Android:** Android SDK + Android Studio، وجهاز أو محاكي Android
- **لـ iOS:** macOS + Xcode 15 أو أحدث + CocoaPods، وجهاز iPhone أو محاكي (وحساب Apple Developer للنشر على جهاز حقيقي)

## التشغيل

```bash
cd mobile
flutter pub get

# شغّل الخادم أولًا (من جذر المشروع):
# python -m src.main ingest --docs ./docs --index ./data/index
# python -m src.main serve --host 0.0.0.0 --port 8000

flutter run
```

ثم في التطبيق: **الإعدادات** ← أدخل عنوان الخادم، مثل `http://192.168.1.10:8000` ← «اختبار الاتصال» ← «حفظ الإعدادات».

> **ملاحظة عن المحاكي:** عنوان `127.0.0.1` داخل محاكي Android يعني المحاكي نفسه لا حاسوبك. استخدم `10.0.2.2` لمحاكي Android، أو عنوان IP الشبكة المحلية لحاسوبك لجهاز حقيقي. على محاكي iOS يعمل `127.0.0.1`.

## بناء Android

```bash
cd mobile
flutter build apk --release            # ملف APK واحد
# أو: flutter build appbundle --release  # حزمة Google Play
```

- ملف APK: `build/app/outputs/flutter-apk/app-release.apk`
- معرّف الحزمة: `com.abdfaith.docchat`
- **التوقيع للإصدار:** أنشئ مفتاحًا وملف `android/key.properties` (لا يُرفع إلى Git)، ثم أعد البناء. انظر [تعليمات Flutter للتوقيع](https://docs.flutter.dev/deployment/android).

## بناء iOS

```bash
cd mobile
flutter build ios --release   # ثم افتح ios/Runner.xcworkspace في Xcode للأرشفة
# أو من Xcode مباشرة: Product ← Archive
```

- معرّف الحزمة: `com.abdfaith.docchat`
- يحتاج حساب Apple Developer للتثبيت على جهاز حقيقي أو النشر على App Store.
- تثبيت CocoaPods أول مرة: `cd ios && pod install`

## بنية المجلد

```
mobile/
├── pubspec.yaml
├── lib/
│   ├── main.dart                 # نقطة الدخول + التنقل (RTL عربي أولًا)
│   ├── models/
│   │   ├── document.dart         # المستند
│   │   ├── chat_message.dart     # رسالة المحادثة
│   │   └── citation.dart         # الاستشهاد (ملف + صفحة + اقتباس)
│   ├── services/
│   │   └── api_client.dart       # عميل الخادم + الوضع التجريبي + حفظ الإعدادات
│   └── screens/
│       ├── documents_screen.dart # رفع/عرض المستندات
│       ├── chat_screen.dart      # السؤال والإجابات الموثّقة
│       └── settings_screen.dart  # عنوان الخادم ومساحة العمل
├── android/                      # إعدادات Android (Manifest + Gradle + MainActivity)
└── ios/                          # إعدادات iOS (Info.plist + AppDelegate + Xcode)
```

## كيف يعمل مع الخادم

| التطبيق | الخادم (FastAPI) |
|---|---|
| اختبار الاتصال | `GET /health` ← `{"status": "ok", "chunks": N}` |
| السؤال | `POST /ask` مع `{"question": "..."}` ← `{"text", "citations", "mode", "sources"}` |
| الرفع | `POST /documents/upload` (مخططة — انظر الملاحظة أدناه) |
| القائمة | `GET /documents` (مخططة — انظر الملاحظة أدناه) |

> **⚠️ ملاحظة مهمة:** خادم المشروع الحالي (`src/main.py`) يقدّم `/health` و `/ask` فقط، ولا يقدّم نقطة رفع أو قائمة مستندات بعد. التطبيق يحاول النقطتين المخططتين، وعند غيابهما يشرح للمستخدم إضافة المستندات من الخادم بأمر `ingest`:
> ```bash
> python -m src.main ingest --docs ./docs --index ./data/index
> python -m src.main serve --host 0.0.0.0 --port 8000
> ```
> أما الاستيعاب نفسه (PDF/Word/OCR عربي) فيجري على الخادم، لا على الهاتف — الهاتف واجهة فقط.

## ملاحظة OCR

الـ OCR العربي (Tesseract `ara`) يعمل على **الخادم** عند استيعاب الملفات الممسوحة، لا داخل التطبيق. التطبيق يرفع الصورة كما هي، والخادم يستخرج نصها ويفهرسه. لا حاجة لأي مكتبة OCR على الهاتف.

---

# Mobile App (English)

> **One Flutter app that builds both Android and iOS** — ask your Arabic documents from your phone and get answers cited to the source.

## Features

- **Documents:** upload Arabic PDFs, Word (`.docx`), and scanned images (PNG/JPG) from your phone; list documents.
- **Chat:** ask in Arabic and get an answer with **citations**: file name, page number, and quoted passage.
- **Settings:** server URL, workspace name, connection test, Demo Mode.
- **Demo Mode:** without a server, try the app on a built-in sample document (an employment contract) with a canned cited answer.
- **Privacy:** no API keys in the app, ever — only the server URL, stored locally on your device.
- **Arabic-first:** full RTL interface from the start.

## Requirements

- Flutter SDK 3.22+ (Dart 3.4+)
- **Android:** Android SDK + Android Studio, device or emulator
- **iOS:** macOS + Xcode 15+ + CocoaPods, iPhone or simulator (Apple Developer account for real-device install / App Store)

## Run

```bash
cd mobile
flutter pub get

# Start the server first (from the project root):
# python -m src.main ingest --docs ./docs --index ./data/index
# python -m src.main serve --host 0.0.0.0 --port 8000

flutter run
```

Then in the app: **Settings** → enter the server URL, e.g. `http://192.168.1.10:8000` → "Test connection" → "Save settings".

> **Emulator note:** `127.0.0.1` inside the Android emulator means the emulator itself, not your computer. Use `10.0.2.2` for the Android emulator, or your computer's LAN IP for a real device. `127.0.0.1` works on the iOS simulator.

## Build Android

```bash
cd mobile
flutter build apk --release            # single APK
# or: flutter build appbundle --release  # Google Play bundle
```

- APK: `build/app/outputs/flutter-apk/app-release.apk`
- Package ID: `com.abdfaith.docchat`
- **Release signing:** create a key and `android/key.properties` (never commit it), then rebuild. See [Flutter's Android signing docs](https://docs.flutter.dev/deployment/android).

## Build iOS

```bash
cd mobile
flutter build ios --release   # then open ios/Runner.xcworkspace in Xcode to archive
# or archive directly from Xcode: Product → Archive
```

- Bundle ID: `com.abdfaith.docchat`
- Needs an Apple Developer account for real-device install or App Store release.
- First CocoaPods install: `cd ios && pod install`

## How it talks to the server

| App | Server (FastAPI) |
|---|---|
| Connection test | `GET /health` → `{"status": "ok", "chunks": N}` |
| Ask | `POST /ask` with `{"question": "..."}` → `{"text", "citations", "mode", "sources"}` |
| Upload | `POST /documents/upload` (planned — see note) |
| List | `GET /documents` (planned — see note) |

> **⚠️ Note:** the current project server (`src/main.py`) only exposes `/health` and `/ask`; it has no upload or document-list endpoint yet. The app tries the planned endpoints and, when they are absent, explains how to add documents from the server with the `ingest` command. Ingest itself (PDF/Word/Arabic OCR) runs on the server, not on the phone — the phone is only the interface.

## OCR note

Arabic OCR (Tesseract `ara`) runs on the **server** when ingesting scanned files, not inside the app. The app uploads the image as-is; the server extracts and indexes its text. No OCR library is needed on the phone.

