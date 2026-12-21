import 'package:flutter_test/flutter_test.dart';
import 'package:freshfarm/core/utils/trace_qr.dart';

void main() {
  test('QR links open a public trace page and remain readable in app', () {
    const code = 'BATCH-002-2026-5D110314-318';
    final url = TraceQr.urlForBatch(code);
    expect(url, startsWith('https://'));
    expect(Uri.parse(url).queryParameters['code'], code);
    expect(TraceQr.codeFromScan(url), code);
    expect(TraceQr.codeFromScan('FRESHFARM-TRACE:$code'), code);
    expect(TraceQr.codeFromScan(code), code);
  });
}
