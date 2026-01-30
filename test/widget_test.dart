// CrisisNet Widget Tests
import 'package:flutter_test/flutter_test.dart';
import 'package:crisisnet/main.dart';

void main() {
  testWidgets('CrisisNet app launches', (WidgetTester tester) async {
    // Build our app and trigger a frame
    await tester.pumpWidget(const CrisisNetApp());

    // Verify splash screen shows app name
    expect(find.text('CrisisNet'), findsOneWidget);
    expect(find.text('Real-Time Disaster Alerts'), findsOneWidget);
  });
}
