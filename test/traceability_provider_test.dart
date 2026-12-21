import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:freshfarm/providers/traceability_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('unknown QR never opens an unrelated demo batch', () async {
    SharedPreferences.setMockInitialValues({});
    final provider = TraceabilityProvider();
    await provider.loadBatches();
    expect(provider.batches, isNotEmpty);
    expect(await provider.findBatch('NOT-A-REAL-BATCH'), isNull);
    expect(provider.selectedBatch, isNull);
    expect(await provider.findBatch(provider.batches.first.id), isNotNull);
    expect(
      await provider.findBatch('FRESHFARM-TRACE:${provider.batches.first.id}'),
      isNotNull,
    );
    provider.dispose();
  });
}
