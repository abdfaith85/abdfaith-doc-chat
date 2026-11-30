import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat_message.dart';
import '../models/citation.dart';
import '../models/document.dart';

/// عميل خادم Abdfaith Doc Chat (FastAPI).
///
/// الخادم المحلي يقدّم:
///   GET  /health  -> {"status": "ok", "chunks": N}
///   POST /ask     -> {"question", "text", "citations", "mode", "sources"}
///
/// لا توجد مفاتيح API هنا أبدًا: عنوان الخادم يُدخله المستخدم في
/// شاشة الإعدادات ويُحفظ محليًا على الجهاز فقط.
///
/// وضع تجريبي (Demo Mode): عندما لا يكون هناك خادم مضبوط، يعمل
/// التطبيق على مستند عيّنة محلي وإجابة جاهزة موثّقة، حتى يجربه
/// المستخدم دون تشغيل الخادم.
class ApiClient {
  static const String _kServerUrl = 'server_url';
  static const String _kWorkspace = 'workspace';
  static const String _kDemoMode = 'demo_mode';

  static const String defaultWorkspace = 'الفريق';

  final http.Client _http;

  ApiClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  // ---------------------------------------------------------------- إعدادات

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// عنوان الخادم كما أدخله المستخدم (مثال: http://192.168.1.10:8000).
  Future<String?> getServerUrl() async =>
      (await _prefs).getString(_kServerUrl);

  Future<void> setServerUrl(String url) async {
    final prefs = await _prefs;
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.isEmpty) {
      await prefs.remove(_kServerUrl);
    } else {
      await prefs.setString(_kServerUrl, clean);
    }
  }

  /// اسم مساحة العمل / الفريق.
  Future<String> getWorkspace() async =>
      (await _prefs).getString(_kWorkspace) ?? defaultWorkspace;

  Future<void> setWorkspace(String name) async {
    final prefs = await _prefs;
    final clean = name.trim();
    if (clean.isEmpty) {
      await prefs.remove(_kWorkspace);
    } else {
      await prefs.setString(_kWorkspace, clean);
    }
  }

  /// هل الوضع التجريبي مفعّل يدويًا؟ يُفعّل تلقائيًا أيضًا
  /// عند غياب عنوان الخادم.
  Future<bool> isDemoMode() async {
    final prefs = await _prefs;
    if (prefs.getBool(_kDemoMode) ?? false) return true;
    return prefs.getString(_kServerUrl) == null;
  }

  Future<void> setDemoMode(bool value) async =>
      (await _prefs).setBool(_kDemoMode, value);

  // ------------------------------------------------------------- فحص الخادم

  /// يتحقق من أن الخادم يستجيب على GET /health.
  /// يعيد عدد المقاطع المفهرسة، أو null عند تعذّر الاتصال.
  Future<int?> checkHealth() async {
    final base = await getServerUrl();
    if (base == null || base.isEmpty) return null;
    try {
      final response = await _http
          .get(Uri.parse('$base/health'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['status'] != 'ok') return null;
      return (data['chunks'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  // ------------------------------------------------------------------ السؤال

  /// يسأل عن المستندات. في الوضع التجريبي يعيد الإجابة الجاهزة،
  /// وإلا يرسل POST /ask إلى الخادم.
  Future<ChatMessage> askQuestion(String question) async {
    final clean = question.trim();
    if (clean.isEmpty) {
      throw ArgumentError('السؤال فارغ');
    }
    if (await isDemoMode()) {
      return _demoAnswer(clean);
    }
    final base = await getServerUrl();
    if (base == null || base.isEmpty) {
      throw StateError('لم يُضبط عنوان الخادم. أدخله في الإعدادات.');
    }
    late http.Response response;
    try {
      response = await _http
          .post(
            Uri.parse('$base/ask'),
            headers: {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode({'question': clean}),
          )
          .timeout(const Duration(seconds: 60));
    } on SocketException {
      throw StateError('تعذّر الاتصال بالخادم. تأكد من العنوان والشبكة.');
    }
    if (response.statusCode != 200) {
      throw StateError(
          'أعاد الخادم الخطأ ${response.statusCode}. تأكد من تشغيله.');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map<String, dynamic>) {
      throw StateError('رد غير متوقع من الخادم.');
    }
    if (data['error'] != null) {
      throw StateError(data['error'].toString());
    }
    final citations = <Citation>[];
    final sources = data['sources'];
    if (sources is List) {
      for (final item in sources) {
        if (item is Map<String, dynamic>) {
          citations.add(Citation.fromJson(item));
        }
      }
    }
    // احتياط: إن لم تأتِ مصادر مفصّلة، ابنِ الاستشهادات من التسميات.
    if (citations.isEmpty && data['citations'] is List) {
      for (final label in (data['citations'] as List)) {
        citations.add(Citation.fromLabel(label.toString()));
      }
    }
    return ChatMessage.answer(
      (data['text'] as String?) ?? 'لا أجد هذه المعلومة في المستندات المرفقة.',
      citations: citations,
      mode: (data['mode'] as String?) ?? 'quote-only',
    );
  }

  // --------------------------------------------------------------- المستندات

  /// يرفع مستندًا إلى الخادم.
  ///
  /// ملاحظة: خادم المشروع الحالي (src/main.py) لا يقدّم نقطة رفع
  /// بعد — الاستيعاب يتم بأمر `ingest` على الخادم نفسه. يحاول هذا
  /// العميل POST /documents/upload (النقطة المخططة)، وعندما يعيد
  /// الخادم 404 يشرح للمستخدم كيف يضيف المستند من الخادم.
  Future<AppDocument> uploadDocument(File file) async {
    final name = file.path.split(Platform.pathSeparator).last;
    if (await isDemoMode()) {
      throw StateError(
          'أنت في الوضع التجريبي: لا يوجد خادم لرفع المستند إليه. '
          'أدخل عنوان الخادم في الإعدادات أولًا.');
    }
    final base = await getServerUrl();
    if (base == null || base.isEmpty) {
      throw StateError('لم يُضبط عنوان الخادم. أدخله في الإعدادات.');
    }
    final request =
        http.MultipartRequest('POST', Uri.parse('$base/documents/upload'));
    request.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await request.send().timeout(const Duration(minutes: 5));
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode == 404) {
      throw StateError(
          'الخادم الحالي لا يقدّم نقطة رفع بعد. أضف المستند من الخادم '
          'بأمر: python -m src.main ingest --docs ./docs --index ./data/index '
          'ثم أعد تشغيل الخادم.');
    }
    if (streamed.statusCode != 200 && streamed.statusCode != 201) {
      throw StateError('فشل الرفع (رمز ${streamed.statusCode}). $body');
    }
    final size = await file.length();
    return AppDocument(
      name: name,
      sizeBytes: size,
      uploaded: true,
    );
  }

  /// قائمة المستندات.
  ///
  /// الخادم الحالي لا يقدّم نقطة قائمة بعد، فيعيد العميل في الوضع
  /// التجريبي مستند العيّنة، وفي وضع الخادم قائمة فارغة مع رسالة
  /// توضيحية تعرضها الشاشة. (نقطة GET /documents مخططة للخادم.)
  Future<List<AppDocument>> listDocuments() async {
    if (await isDemoMode()) {
      return const [
        AppDocument(
          name: 'عقد-عمل-عيّنة.pdf',
          pageCount: 2,
          uploaded: true,
        ),
      ];
    }
    final base = await getServerUrl();
    if (base == null || base.isEmpty) return const [];
    try {
      final response = await _http
          .get(Uri.parse('$base/documents'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 404) return const [];
      if (response.statusCode != 200) return const [];
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is List) {
        return data
            .whereType<Map<String, dynamic>>()
            .map(AppDocument.fromJson)
            .toList();
      }
      if (data is Map<String, dynamic> && data['documents'] is List) {
        return (data['documents'] as List)
            .whereType<Map<String, dynamic>>()
            .map(AppDocument.fromJson)
            .toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  void dispose() => _http.close();

  // ------------------------------------------------------------ الوضع التجريبي

  /// مستند العيّنة المحلي (نص عربي قصير يحاكي عقد عمل).
  static const String demoDocumentText = '''
عقد عمل — مستند العيّنة (للعرض فقط)

المادة الأولى: مدة العقد
مدة هذا العقد سنة واحدة تبدأ من تاريخ التوقيع، وتتجدد تلقائيًا لمدة
مماثلة ما لم يُخطر أحد الطرفين الطرف الآخر كتابةً قبل ثلاثين يومًا
من تاريخ الانتهاء.

المادة الثانية: فسخ العقد
يجوز لأي طرف فسخ العقد بإشعار كتابي قبل ثلاثين يومًا، مع دفع جميع
المستحقات حتى تاريخ الفسخ. ولا يجوز الفسخ الفوري إلا في حالة الإخلال
الجسيم ببنود العقد بعد إنذار كتابي ومهلة خمسة عشر يومًا للتصحيح.
''';

  /// إجابة جاهزة موثّقة من مستند العيّنة، لعرضها دون خادم.
  ChatMessage _demoAnswer(String question) {
    const quote =
        'يجوز لأي طرف فسخ العقد بإشعار كتابي قبل ثلاثين يومًا، مع دفع جميع المستحقات حتى تاريخ الفسخ.';
    const citation = Citation(
      source: 'عقد-عمل-عيّنة.pdf',
      pageNumber: 1,
      quote: quote,
    );
    final lower = question.toLowerCase();
    final aboutTermination =
        lower.contains('فسخ') || lower.contains('إنهاء') || lower.contains('إلغاء');
    final text = aboutTermination
        ? 'نعم، يجوز فسخ العقد بإشعار كتابي قبل ثلاثين يومًا، مع دفع جميع المستحقات حتى تاريخ الفسخ. أما الفسخ الفوري فلا يجوز إلا في حالة الإخلال الجسيم بعد إنذار كتابي ومهلة خمسة عشر يومًا للتصحيح.\n\n(إجابة تجريبية من مستند العيّنة — فعّل الخادم للحصول على إجابات من مستنداتك.)'
        : 'هذا عرض تجريبي: جرب سؤالًا عن فسخ العقد، مثل: «ما هي شروط فسخ العقد؟»\n\nمثال على إجابة موثّقة:\n«$quote»\nالمصدر: عقد-عمل-عيّنة.pdf — صفحة 1';
    return ChatMessage.answer(
      text,
      citations: const [citation],
      mode: 'demo',
    );
  }
}
