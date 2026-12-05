/// A speech recognition or conversation model that cannot be used. Pure Dart.
class ChatModelException implements Exception {
  /// Creates the exception.
  const ChatModelException(this.message);

  /// What went wrong, in plain words.
  final String message;

  @override
  String toString() => 'ChatModelException: $message';
}
