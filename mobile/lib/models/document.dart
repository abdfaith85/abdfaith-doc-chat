/// مستند في مساحة العمل: ملف PDF أو Word أو صورة ممسوحة.
/// Document in the workspace: a PDF, Word, or scanned-image file.
class AppDocument {
  /// اسم الملف كما يظهر للمستخدم، مثل "عقد-العمل.pdf".
  final String name;

  /// المسار أو المعرف الذي يعرفه الخادم (إن وجد).
  final String? serverPath;

  /// عدد الصفحات، إن عرفه الخادم.
  final int? pageCount;

  /// حجم الملف بالبايت (محليًا بعد الاختيار).
  final int? sizeBytes;

  /// هل رُفع هذا المستند إلى الخادم واستُوعب في الفهرس؟
  final bool uploaded;

  const AppDocument({
    required this.name,
    this.serverPath,
    this.pageCount,
    this.sizeBytes,
    this.uploaded = false,
  });

  factory AppDocument.fromJson(Map<String, dynamic> json) {
    return AppDocument(
      name: (json['name'] ?? json['source'] ?? 'مستند بدون اسم') as String,
      serverPath: json['path'] as String?,
      pageCount: (json['page_count'] ?? json['pages']) as int?,
      sizeBytes: json['size_bytes'] as int?,
      uploaded: (json['uploaded'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'path': serverPath,
        'page_count': pageCount,
        'size_bytes': sizeBytes,
        'uploaded': uploaded,
      };

  /// حجم مقروء للعرض، مثل "2.4 م.ب".
  String get sizeLabel {
    final bytes = sizeBytes;
    if (bytes == null) return '';
    if (bytes < 1024) return '$bytes بايت';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} ك.ب';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} م.ب';
  }

  /// امتداد الملف بالأحرف الصغيرة، مثل "pdf".
  String get extensionLabel {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }
}
