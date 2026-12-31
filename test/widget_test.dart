import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaaknow_app/main.dart';

void main() {
  testWidgets('VaaknowApp mounts without throwing', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: VaaknowApp()));
    expect(find.byType(VaaknowApp), findsOneWidget);
  });
}
