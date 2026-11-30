import 'package:flutter/material.dart';

import '../services/api_client.dart';

/// شاشة الإعدادات: عنوان الخادم واسم مساحة العمل والوضع التجريبي.
/// Settings screen: server URL, workspace name, and Demo Mode.
///
/// لا تُحفظ هنا أي مفاتيح API — عنوان الخادم فقط، ويُحفظ محليًا
/// على الجهاز عبر SharedPreferences.
class SettingsScreen extends StatefulWidget {
  final ApiClient apiClient;
  final VoidCallback onSettingsChanged;

  const SettingsScreen({
    super.key,
    required this.apiClient,
    required this.onSettingsChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _workspaceController = TextEditingController();
  bool _demoMode = false;
  bool _saving = false;
  String? _healthMessage;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final url = await widget.apiClient.getServerUrl();
    final workspace = await widget.apiClient.getWorkspace();
    final demo = await widget.apiClient.isDemoMode();
    if (!mounted) return;
    setState(() {
      _urlController.text = url ?? '';
      _workspaceController.text = workspace;
      _demoMode = demo;
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    _workspaceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.apiClient.setServerUrl(_urlController.text);
    await widget.apiClient.setWorkspace(_workspaceController.text);
    await widget.apiClient.setDemoMode(_demoMode);
    if (!mounted) return;
    setState(() => _saving = false);
    widget.onSettingsChanged();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ الإعدادات.')),
    );
  }

  Future<void> _checkConnection() async {
    setState(() {
      _checking = true;
      _healthMessage = null;
    });
    final chunks = await widget.apiClient.checkHealth();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _healthMessage = chunks == null
          ? 'تعذّر الاتصال بالخادم. تأكد من العنوان وأن الخادم يعمل.'
          : 'متصل ✓ — الفهرس يحتوي على $chunks مقطعًا.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'الخادم',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _urlController,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'عنوان الخادم',
              hintText: 'http://192.168.1.10:8000',
              helperText: 'عنوان خادم Abdfaith Doc Chat — بدون مفتاح API',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _checking ? null : _checkConnection,
                  icon: _checking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi),
                  label: const Text('اختبار الاتصال'),
                ),
              ),
            ],
          ),
          if (_healthMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _healthMessage!,
              textDirection: TextDirection.rtl,
            ),
          ],
          const Divider(height: 32),
          const Text(
            'مساحة العمل',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _workspaceController,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(
              labelText: 'اسم الفريق / مساحة العمل',
              border: OutlineInputBorder(),
            ),
          ),
          const Divider(height: 32),
          SwitchListTile(
            title: const Text('الوضع التجريبي'),
            subtitle: const Text(
              'إجابات جاهزة من مستند عيّنة دون خادم — لتجربة التطبيق فقط.',
            ),
            value: _demoMode,
            onChanged: (value) => setState(() => _demoMode = value),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ الإعدادات'),
          ),
          const SizedBox(height: 16),
          const Text(
            'ملاحظة الخصوصية: المستندات تبقى على خادمك أنت. لا تُرسل أي مفاتيح API من هذا التطبيق؛ الخادم يأخذ مفتاح النموذج من متغيرات بيئته هو.',
            textDirection: TextDirection.rtl,
          ),
        ],
      ),
    );
  }
}
