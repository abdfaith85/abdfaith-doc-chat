/// استشهاد بمصدر: اسم الملف ورقم الصفحة ونص الاقتباس.
/// A citation: file name, page number, and the quoted passage.
class Citation {
  /// اسم الملف المصدر، مثل "عقد-العمل.pdf".
  final String source;

  /// رقم الصفحة (0 إذا لم يُعرف).
  final int pageNumber;

  /// نص الاقتباس من المقطع المسترجع.
  final String quote;

  /// درجة الصلة (0..1) إن أعادها الخادم.
  final double? score;

  const Citation({
    required this.source,
    required this.pageNumber,
    required this.quote,
    this.score,
  });

  /// يبني استشهادًا من مصدر أعاده الخادم في حقل `sources`
  /// من إجابة `/ask`. الخادم يعيد كل مصدر كقاموس مسطّح فيه
  /// حقول المقطع نفسه (`text`, `source`, `page_number`).
  factory Citation.fromJson(Map<String, dynamic> json) {
    return Citation(
      source: (json['source'] as String?) ?? 'مستند بدون اسم',
      pageNumber: (json['page_number'] as num?)?.toInt() ?? 0,
      quote: (json['text'] as String?) ?? '',
      score: (json['score'] as num?)?.toDouble(),
    );
  }

  /// كما يعرضها الخادم في قائمة `citations`: "عقد-العمل.pdf — صفحة 3".
  factory Citation.fromLabel(String label, {String quote = ''}) {
    // الصيغة: "<اسم الملف> — صفحة <رقم>" أو "<اسم الملف> — المستند".
    final parts = label.split(' — ');
    var page = 0;
    if (parts.length > 1) {
      final match = RegExp(r'(\d+)').firstMatch(parts[1]);
      if (match != null) page = int.tryParse(match.group(1)!) ?? 0;
    }
    return Citation(
      source: parts.first,
      pageNumber: page,
      quote: quote,
    );
  }

  /// "عقد-العمل.pdf — صفحة 3" (مطابق لصيغة الخادم في `Chunk.citation()`).
  String get label {
    final page = pageNumber > 0 ? 'صفحة $pageNumber' : 'المستند';
    return '$source — $page';
  }

  Map<String, dynamic> toJson() => {
        'source': source,
        'page_number': pageNumber,
        'text': quote,
        'score': score,
      };
}
