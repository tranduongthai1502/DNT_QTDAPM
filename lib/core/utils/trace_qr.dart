class TraceQr {
  static const String _origin = String.fromEnvironment(
    'TRACEABILITY_WEB_BASE_URL',
    defaultValue: 'https://dntqtdapm-backend.vercel.app',
  );

  static String urlForBatch(String batchId) {
    final base = _origin.replaceFirst(RegExp(r'/$'), '');
    return '$base/api/traceBatch?code=${Uri.encodeQueryComponent(batchId)}';
  }

  static String? codeFromScan(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    if (value.toUpperCase().startsWith('FRESHFARM-TRACE:')) {
      return value.substring('FRESHFARM-TRACE:'.length).trim();
    }
    final uri = Uri.tryParse(value);
    if (uri != null && uri.path.endsWith('/api/traceBatch')) {
      return uri.queryParameters['code']?.trim();
    }
    return value;
  }
}
