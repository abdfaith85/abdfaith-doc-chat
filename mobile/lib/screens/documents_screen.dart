import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/document.dart';
import '../services/api_client.dart';

/// شاشة المستندات: عرض القائمة ورفع ملف عربي جديد.
/// Documents screen: list documents and upload a new Arabic file.
class DocumentsScreen extends StatefulWidget {
  final ApiClient apiClient;

  const DocumentsScreen({super.key, required this.apiClient});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  List<AppDocument> _documents = [];
  bool _loading = true;
  bool _uploading = false;
  bool _demoMode = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final demo = await widget.apiClient.isDemoMode();
      final docs = await widget.apiClient.listDocuments();
      if (!mounted) return;
      setState(() {
        _demoMode = demo;
        _documents = docs;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _pickAndUpload() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'docx', 'png', 'jpg', 'jpeg'],
      allowMultiple: false,
      withData: false,
    );
    if (result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null) {
      _showSnack('تعذّر الوصول إلى الملف المختار.');
      return;
    }
    setState(() => _uploading = true);
    try {
      final doc = await widget.apiClient.uploadDocument(File(path));
      if (!mounted) return;
      setState(() {
        _documents = [..._documents, doc];
        _uploading = false;
      });
      _showSnack('تم رفع «${doc.name}» بنجاح.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploading = false);
      _showSnack(e.toString());
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, textDirection: TextDirection.rtl)),
    );
  }

  void _showDemoDocument() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('عقد-عمل-عيّنة.pdf'),
        content: const SingleChildScrollView(
          child: Text(
            ApiClient.demoDocumentText,
            textDirection: TextDirection.rtl,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('المستندات'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تحديث',
            onPressed: _refresh,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_demoMode)
                  Container(
                    width: double.infinity,
                    color: Colors.amber.shade100,
                    padding: const EdgeInsets.all(12),
                    child: const Text(
                      'وضع تجريبي: لا يوجد خادم متصل. هذه مستندات عيّنة فقط — أدخل عنوان الخادم في الإعدادات لرفع مستنداتك.',
                      textDirection: TextDirection.rtl,
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                      textDirection: TextDirection.rtl,
                    ),
                  ),
                Expanded(
                  child: _documents.isEmpty
                      ? const Center(
                          child: Text(
                            'لا توجد مستندات بعد.\nاضغط «+» لرفع ملف PDF أو Word أو صورة ممسوحة.',
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                          ),
                        )
                      : ListView.builder(
                          itemCount: _documents.length,
                          itemBuilder: (context, index) {
                            final doc = _documents[index];
                            return ListTile(
                              leading: Icon(
                                doc.extensionLabel == 'pdf'
                                    ? Icons.picture_as_pdf
                                    : doc.extensionLabel == 'docx'
                                        ? Icons.description
                                        : Icons.image,
                              ),
                              title: Text(doc.name),
                              subtitle: Text(
                                [
                                  if (doc.pageCount != null)
                                    '${doc.pageCount} صفحة',
                                  if (doc.sizeLabel.isNotEmpty)
                                    doc.sizeLabel,
                                  doc.uploaded ? 'مُستوعَب' : 'بانتظار الرفع',
                                ].join(' • '),
                              ),
                              onTap: _demoMode ? _showDemoDocument : null,
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _uploading ? null : _pickAndUpload,
        icon: _uploading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.upload_file),
        label: Text(_uploading ? 'جارٍ الرفع…' : 'رفع مستند'),
      ),
    );
  }
}
