class AppException implements Exception {
  const AppException(
    this.message, {
    this.code,
    this.isNetworkError = false,
  });

  final String message;
  final String? code;
  final bool isNetworkError;

  @override
  String toString() => message;
}
