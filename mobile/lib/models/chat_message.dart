import 'citation.dart';

/// رسالة واحدة في المحادثة: سؤال من المستخدم أو إجابة موثّقة.
/// One message in the chat: a user question or a cited answer.
class ChatMessage {
  /// نص الرسالة (السؤال أو نص الإجابة).
  final String text;

  /// true إذا كانت الرسالة من المستخدم، false إذا كانت إجابة النظام.
  final bool isUser;

  /// الاستشهادات المرافقة للإجابة (فارغة لرسائل المستخدم).
  final List<Citation> citations;

  /// وضع الإجابة كما أعاده الخادم: "generate" أو "quote-only" أو "demo".
  final String? mode;

  /// وقت إنشاء الرسالة.
  final DateTime createdAt;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.citations = const [],
    this.mode,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  /// رسالة سؤال من المستخدم.
  factory ChatMessage.user(String text) =>
      ChatMessage(text: text, isUser: true);

  /// رسالة إجابة من الخادم أو من الوضع التجريبي.
  factory ChatMessage.answer(
    String text, {
    List<Citation> citations = const [],
    String? mode,
  }) =>
      ChatMessage(
        text: text,
        isUser: false,
        citations: citations,
        mode: mode,
      );

  /// وصف قصير لوضع الإجابة لعرضه للمستخدم.
  String get modeLabel {
    switch (mode) {
      case 'generate':
        return 'إجابة مولّدة من المقاطع';
      case 'quote-only':
        return 'وضع الاقتباس فقط';
      case 'demo':
        return 'وضع تجريبي';
      default:
        return '';
    }
  }
}
