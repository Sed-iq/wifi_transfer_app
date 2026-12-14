// Smoke test for the Wifi Transfer home screen.
//
// Verifies the app boots end to end through GetX (bindings, controller,
// services) and renders the home view without throwing. Directory listing
// touches the real filesystem via path_provider, which has no platform
// implementation under `flutter test`; we only assert the screen renders
// and shows its start/stop control, not that a live listing loads.

import 'package:flutter_test/flutter_test.dart';

import 'package:wifi_transfer/main.dart';

void main() {
  testWidgets('HomeView renders without throwing', (WidgetTester tester) async {
    await tester.pumpWidget(const WifiTransferApp());
    await tester.pump();

    expect(find.text('Wifi Transfer'), findsOneWidget);
    expect(find.text('STOPPED'), findsOneWidget);
    expect(find.text('Start server'), findsOneWidget);
  });
}
