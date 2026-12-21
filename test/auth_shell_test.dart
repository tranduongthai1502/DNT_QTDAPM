import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freshfarm/views/screens/auth/auth_shell.dart';

void main() {
  testWidgets('Auth shell lays out at wide and narrow viewport sizes', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final size in [
      const Size(1200, 800),
      const Size(1200, 400),
      const Size(400, 800),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(
          home: AuthShell(
            title: 'Đăng nhập',
            subtitle: 'Vui lòng đăng nhập',
            child: SizedBox(height: 400, child: Text('Biểu mẫu')),
          ),
        ),
      );

      expect(tester.takeException(), isNull, reason: 'Viewport: $size');
      expect(find.text('Biểu mẫu'), findsOneWidget);
    }
  });
}
