import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/chat_screen.dart';
import 'screens/documents_screen.dart';
import 'screens/settings_screen.dart';
import 'services/api_client.dart';

/// نقطة دخول تطبيق Abdfaith Doc Chat للجوال (Android و iOS).
/// واجهة عربية أولًا بالكامل (RTL)، بثلاث شاشات:
/// المستندات، المحادثة، الإعدادات.
void main() {
  runApp(const DocChatApp());
}

class DocChatApp extends StatefulWidget {
  const DocChatApp({super.key});

  @override
  State<DocChatApp> createState() => _DocChatAppState();
}

class _DocChatAppState extends State<DocChatApp> {
  final ApiClient _apiClient = ApiClient();
  int _index = 0;
  String _workspace = ApiClient.defaultWorkspace;

  @override
  void initState() {
    super.initState();
    _loadWorkspace();
  }

  Future<void> _loadWorkspace() async {
    final name = await _apiClient.getWorkspace();
    if (mounted) setState(() => _workspace = name);
  }

  @override
  void dispose() {
    _apiClient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DocumentsScreen(apiClient: _apiClient),
      ChatScreen(apiClient: _apiClient),
      SettingsScreen(
        apiClient: _apiClient,
        onSettingsChanged: _loadWorkspace,
      ),
    ];
    return MaterialApp(
      title: 'محادثة المستندات العربية',
      debugShowCheckedModeBanner: false,
      // عربي أولًا: RTL افتراضيًا مع دعم إنجليزي.
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: IndexedStack(index: _index, children: screens),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.folder),
                label: 'المستندات',
              ),
              NavigationDestination(
                icon: Icon(Icons.chat_bubble),
                label: 'المحادثة',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings),
                label: 'الإعدادات',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
